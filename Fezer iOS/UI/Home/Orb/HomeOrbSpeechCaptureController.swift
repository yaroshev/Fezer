import AVFoundation
import Speech
import SwiftUI

@MainActor
final class HomeOrbSpeechCaptureController: NSObject, ObservableObject {
    enum Phase: Equatable {
        case idle
        case listening
        case processing
        case unavailable(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var transcript = ""
    @Published private(set) var audioLevel: CGFloat = 0

    private let audioEngine = AVAudioEngine()
    private let audioSession = AVAudioSession.sharedInstance()
    private var speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: Locale.preferredLanguages.first ?? "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var silenceWorkItem: DispatchWorkItem?
    /// Eased level for the orb — fast-ish attack, slower decay (reads like a physical meter, not a raw buffer).
    private var smoothedLevel: CGFloat = 0

    /// How long to keep listening after the last **audible** buffer or **partial** transcript before ending capture.
    private let silenceTimeout: TimeInterval = 2.25
    private let levelThreshold: CGFloat = 0.06

    func toggle() {
        switch phase {
        case .idle, .unavailable:
            Task { await startListening() }
        case .listening:
            finishListening()
        case .processing:
            break
        }
    }

    /// Starts (or restarts) capture for intent-primed pills — always enters listening from a clean session edge.
    func beginListeningSession() async {
        if phase != .idle { stopIfNeeded() }
        await startListening()
    }

    func stopIfNeeded() {
        guard phase != .idle else { return }
        cancelRecognition()
        phase = .idle
        audioLevel = 0
        smoothedLevel = 0
    }

    func clearSession() {
        cancelRecognition()
        phase = .idle
        transcript = ""
        audioLevel = 0
        smoothedLevel = 0
    }

    func seedPrompt(_ prompt: String) {
        transcript = prompt
    }

    var orbState: OrbState? {
        switch phase {
        case .idle:
            return nil
        case .listening:
            return .listening
        case .processing:
            return .waiting
        case .unavailable:
            return .idle
        }
    }

    private func startListening() async {
        guard await requestPermissions() else { return }
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            phase = .unavailable("Speech recognition is unavailable right now.")
            return
        }

        cancelRecognition()
        audioEngine.reset()

        do {
            try audioSession.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            phase = .unavailable("Microphone access could not be started.")
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = speechRecognizer.supportsOnDeviceRecognition
        recognitionRequest = request
        transcript = ""
        audioLevel = 0
        smoothedLevel = 0
        phase = .listening

        let inputNode = audioEngine.inputNode
        // Remove any stale tap **before** querying formats — a lingering tap can leave the node in a
        // state where `inputFormat(forBus:)` still reports 0 sr / 0 ch (especially on iOS 26 Simulator).
        inputNode.removeTap(onBus: 0)
        // Preparing the engine forces the input HAL to negotiate a real format instead of returning
        // the default <0 Hz, 0 ch> placeholder that trips `IsFormatSampleRateAndChannelCountValid` and
        // crashes the app on `installTap`.
        audioEngine.prepare()

        guard let tapFormat = Self.resolveTapFormat(for: inputNode) else {
            cancelRecognition()
            phase = .unavailable("Microphone isn't available on this device right now.")
            return
        }

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: tapFormat) { [weak self] buffer, _ in
            guard let self else { return }
            recognitionRequest?.append(buffer)
            Task { @MainActor in
                self.updateAudioLevel(from: buffer)
            }
        }

        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            cancelRecognition()
            phase = .unavailable("Microphone input could not be started.")
            return
        }

        scheduleSilenceTimeout()

        recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let text = result?.bestTranscription.formattedString, !text.isEmpty {
                    self.transcript = text
                    self.scheduleSilenceTimeout()
                }

                if error != nil {
                    if self.transcript.isEmpty {
                        self.phase = .unavailable("Speech couldn’t be recognized.")
                    } else {
                        self.phase = .idle
                    }
                    self.cancelRecognition()
                    return
                }

                if result?.isFinal == true {
                    self.phase = .idle
                    self.cancelRecognition()
                }
            }
        }
    }

    private func finishListening() {
        guard case .listening = phase else { return }
        phase = .processing
        silenceWorkItem?.cancel()
        silenceWorkItem = nil
        audioLevel = 0
        smoothedLevel = 0
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
    }

    private func cancelRecognition() {
        silenceWorkItem?.cancel()
        silenceWorkItem = nil
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        smoothedLevel = 0
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func updateAudioLevel(from buffer: AVAudioPCMBuffer) {
        guard case .listening = phase, let channelData = buffer.floatChannelData?[0] else { return }

        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return }

        var sum: Float = 0
        for index in 0..<frameLength {
            let sample = channelData[index]
            sum += sample * sample
        }

        let rms = sqrt(sum / Float(frameLength))
        let avgPower = max(-50, min(0, 20 * log10(rms)))
        let linear = CGFloat((avgPower + 50) / 50)
        /// Mild lift (responsive but not “pumped”); smoothing does the rest.
        let target = min(1, pow(max(0, linear), 0.58) * 1.1)

        let attack: CGFloat = 0.4
        let release: CGFloat = 0.14
        if target > smoothedLevel {
            smoothedLevel += (target - smoothedLevel) * attack
        } else {
            smoothedLevel += (target - smoothedLevel) * release
        }
        audioLevel = max(0.02, min(1, smoothedLevel))

        if target > levelThreshold || smoothedLevel > levelThreshold * 0.88 {
            scheduleSilenceTimeout()
        }
    }

    private func scheduleSilenceTimeout() {
        silenceWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.finishListening()
            }
        }

        silenceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + silenceTimeout, execute: workItem)
    }

    /// Picks the first valid format the input node can report. `AVAudioEngine.installTap` asserts
    /// `IsFormatSampleRateAndChannelCountValid(format)` — a 0 sr / 0 ch format from a cold input node
    /// crashes with an NSException we cannot catch from Swift, so we validate up front and fall back.
    private static func resolveTapFormat(for inputNode: AVAudioInputNode) -> AVAudioFormat? {
        let candidates: [AVAudioFormat] = [
            inputNode.inputFormat(forBus: 0),
            inputNode.outputFormat(forBus: 0)
        ]
        if let valid = candidates.first(where: { $0.sampleRate > 0 && $0.channelCount > 0 }) {
            return valid
        }
        // Last-ditch fallback — 44.1 kHz mono float is safe for speech recognition; the OS will convert as needed.
        return AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 44_100,
            channels: 1,
            interleaved: false
        )
    }

    private func requestPermissions() async -> Bool {
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }

        guard speechStatus == .authorized else {
            phase = .unavailable("Enable Speech Recognition in Settings to use the orb.")
            return false
        }

        let micAllowed: Bool
        if #available(iOS 17.0, *) {
            micAllowed = await withCheckedContinuation { continuation in
                AVAudioApplication.requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        } else {
            micAllowed = await withCheckedContinuation { continuation in
                audioSession.requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }

        guard micAllowed else {
            phase = .unavailable("Enable Microphone access in Settings to speak to the orb.")
            return false
        }

        return true
    }
}
