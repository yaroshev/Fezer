import SwiftUI
import AVFoundation
import AudioToolbox

struct SupplyQRCameraView: UIViewControllerRepresentable {
    let onQRCodeScanned: (String) -> Void
    
    func makeUIViewController(context: Context) -> SupplyQRCameraViewController {
        let controller = SupplyQRCameraViewController()
        controller.onQRCodeScanned = onQRCodeScanned
        return controller
    }
    
    func updateUIViewController(_ uiViewController: SupplyQRCameraViewController, context: Context) {}
}

class SupplyQRCameraViewController: UIViewController {
    private var captureSession: AVCaptureSession!
    private var previewLayer: AVCaptureVideoPreviewLayer!
    var onQRCodeScanned: ((String) -> Void)?
    private var lastScannedCode: String?
    private var lastScanTime: Date = Date()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupCamera()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }
    
    private func setupCamera() {
        captureSession = AVCaptureSession()
        
        guard let camera = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: camera) else {
            showCameraError()
            return
        }
        
        if captureSession.canAddInput(input) {
            captureSession.addInput(input)
        }
        
        setupMetadataOutput()
        setupPreviewLayer()
        addScanningOverlay()
        
        DispatchQueue.global().async {
            self.captureSession.startRunning()
        }
    }
    
    private func setupMetadataOutput() {
        let metadataOutput = AVCaptureMetadataOutput()
        if captureSession.canAddOutput(metadataOutput) {
            captureSession.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        }
    }
    
    private func setupPreviewLayer() {
        previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        previewLayer.frame = view.bounds
        previewLayer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(previewLayer)
    }
    
    private func addScanningOverlay() {
        let scanAreaSize: CGFloat = 200
        let scanArea = CGRect(
            x: (view.bounds.width - scanAreaSize) / 2,
            y: (view.bounds.height - scanAreaSize) / 2 - 100,
            width: scanAreaSize,
            height: scanAreaSize
        )
        
        let frameView = createScanFrame(in: scanArea)
        let instructionLabel = createInstructionLabel(below: scanArea)
        
        view.addSubview(frameView)
        view.addSubview(instructionLabel)
    }
    
    private func createScanFrame(in area: CGRect) -> UIView {
        let frameView = UIView(frame: area)
        frameView.layer.borderColor = UIColor.white.cgColor
        frameView.layer.borderWidth = 2
        frameView.layer.cornerRadius = 12
        frameView.backgroundColor = UIColor.clear
        return frameView
    }
    
    private func createInstructionLabel(below scanArea: CGRect) -> UILabel {
        let instructionLabel = UILabel()
        instructionLabel.text = "Point camera at QR code"
        instructionLabel.textColor = .white
        instructionLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        instructionLabel.textAlignment = .center
        instructionLabel.frame = CGRect(
            x: 20,
            y: scanArea.maxY + 20,
            width: view.bounds.width - 40,
            height: 30
        )
        return instructionLabel
    }
    
    private func showCameraError() {
        let label = UILabel()
        label.text = "Camera not available"
        label.textColor = .white
        label.textAlignment = .center
        label.frame = view.bounds
        view.backgroundColor = .black
        view.addSubview(label)
    }
}

extension SupplyQRCameraViewController: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        
        guard let metadataObject = metadataObjects.first,
              let readableObject = metadataObject as? AVMetadataMachineReadableCodeObject,
              let stringValue = readableObject.stringValue else { return }
        
        // Prevent duplicate scans within 2 seconds
        let now = Date()
        if lastScannedCode == stringValue && now.timeIntervalSince(lastScanTime) < 2.0 {
            return
        }
        
        lastScannedCode = stringValue
        lastScanTime = now
        
        // Haptic feedback
        let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
        impactFeedback.impactOccurred()
        
        onQRCodeScanned?(stringValue)
    }
} 