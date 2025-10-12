import SwiftUI

struct ClockInFlowView: View {
    let user: User
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep: ClockInStep = .camera
    @State private var showCamera: Bool = false
    @State private var capturedSelfie: UIImage? = ClockInOutManager.shared.pendingClockInSelfie
    @State private var selectedProject: Project?
    @State private var isEquipped: Bool = false
    
    enum ClockInStep {
        case camera
        case selectProject
        case confirmEquipment
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Step Content
                Group {
                    switch currentStep {
                    case .camera:
                        // If selfie already captured, skip camera step
                        Color.clear
                            .onAppear {
                                if let _ = capturedSelfie {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        currentStep = .selectProject
                                    }
                                } else {
                                    if !showCamera { showCamera = true }
                                }
                            }
                    
                    case .selectProject:
                        SelectProjectView(
                            selectedProject: $selectedProject,
                            onNext: {
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    currentStep = .confirmEquipment
                                }
                            }
                        )
                    
                    case .confirmEquipment:
                        ConfirmEquipmentView(
                            isEquipped: $isEquipped,
                            onComplete: {
                                completeClockIn()
                            }
                        )
                    }
                }
                
                // Bottom Navigation
                if currentStep != .camera {
                    HStack {
                        Button("Back") {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                previousStep()
                            }
                        }
                        .font(.headline)
                        .foregroundColor(.blue)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(10)
                        
                        Spacer()
                        
                        Button("Cancel") {
                            dismiss()
                        }
                        .font(.headline)
                        .foregroundColor(.red)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(10)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .background(Color(.systemBackground))
                } else {
                    // Cancel button for camera step
                    HStack {
                        Spacer()
                        
                        Button("Cancel") {
                            dismiss()
                        }
                        .font(.headline)
                        .foregroundColor(.red)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(10)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .background(Color(.systemBackground))
                }
            }
            .navigationBarHidden(true)
            .overlay {
                if clockInOutManager.isLoading {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    
                    VStack {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(1.5)
                        Text("Clocking In...")
                            .foregroundColor(.white)
                            .font(.headline)
                            .padding(.top)
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onAppear {
            if currentStep == .camera && capturedSelfie == nil { showCamera = true }
        }
        .onChange(of: currentStep) { newStep in
            if newStep == .camera && capturedSelfie == nil { showCamera = true }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraImagePicker(
                sourceType: .camera,
                onImageSelected: { image in
                    capturedSelfie = image
                    ClockInOutManager.shared.pendingClockInSelfie = nil
                    showCamera = false
                    withAnimation(.easeInOut(duration: 0.3)) {
                        currentStep = .selectProject
                    }
                },
                onCancel: {
                    showCamera = false
                    dismiss()
                }
            )
        }
    }
    
    private func previousStep() {
        switch currentStep {
        case .selectProject:
            currentStep = .camera
        case .confirmEquipment:
            currentStep = .selectProject
        case .camera:
            break
        }
    }
    
    private func completeClockIn() {
        guard let selfie = capturedSelfie,
              let project = selectedProject else {
            return
        }
        
        Task {
            await clockInOutManager.processClockIn(
                user: user,
                selfieImage: selfie,
                project: project,
                isEquipped: isEquipped
            )
            
            if clockInOutManager.error == nil {
                dismiss()
            }
        }
    }
}

struct ClockInFlowView_Previews: PreviewProvider {
    static var previews: some View {
        ClockInFlowView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .user
        ))
    }
} 