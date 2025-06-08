import SwiftUI

struct ClockOutFlowView: View {
    let user: User
    @StateObject private var clockInOutManager = ClockInOutManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep: ClockOutStep = .camera
    @State private var capturedSelfie: UIImage?
    @State private var workNotes: String = ""
    @State private var workPhotos: [UIImage] = []
    @State private var showImagePicker = false
    
    enum ClockOutStep {
        case camera
        case workSummary
    }
    
    var body: some View {
        NavigationView {
            VStack {
                // Progress Indicator
                ProgressView(value: progressValue, total: 1.0)
                    .progressViewStyle(LinearProgressViewStyle())
                    .padding()
                
                // Step Content
                Group {
                    switch currentStep {
                    case .camera:
                        CameraView(
                            title: "Verify Clock Out",
                            subtitle: "Take a selfie to confirm you're clocking out",
                            onImageCaptured: { image in
                                capturedSelfie = image
                                withAnimation {
                                    currentStep = .workSummary
                                }
                            }
                        )
                    
                    case .workSummary:
                        WorkSummaryView(
                            notes: $workNotes,
                            workPhotos: $workPhotos,
                            onComplete: {
                                completeClockOut()
                            }
                        )
                    }
                }
                
                Spacer()
                
                // Navigation Buttons
                HStack {
                    if currentStep != .camera {
                        Button("Back") {
                            withAnimation {
                                currentStep = .camera
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    Spacer()
                    
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(.red)
                }
                .padding()
            }
            .navigationTitle("Clock Out")
            .navigationBarTitleDisplayMode(.inline)
            .overlay {
                if clockInOutManager.isLoading {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    
                    VStack {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(1.5)
                        Text("Clocking Out...")
                            .foregroundColor(.white)
                            .font(.headline)
                            .padding(.top)
                    }
                }
            }
        }
    }
    
    private var progressValue: Double {
        switch currentStep {
        case .camera:
            return 0.5
        case .workSummary:
            return 1.0
        }
    }
    
    private func completeClockOut() {
        guard let selfie = capturedSelfie else {
            return
        }
        
        Task {
            await clockInOutManager.processClockOut(
                selfieImage: selfie,
                notes: workNotes.isEmpty ? nil : workNotes,
                workPhotos: workPhotos
            )
            
            if clockInOutManager.error == nil {
                dismiss()
            }
        }
    }
}

struct WorkSummaryView: View {
    @Binding var notes: String
    @Binding var workPhotos: [UIImage]
    let onComplete: () -> Void
    
    @State private var showImagePicker = false
    @State private var showCamera = false
    @State private var showPhotoSourceSelection = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 80))
                        .foregroundColor(.blue)
                    
                    Text("Work Summary")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Add notes and photos of your completed work")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .padding(.top, 40)
                
                // Work Notes Section
                VStack(alignment: .leading, spacing: 12) {
                    Text("Work Notes")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    TextEditor(text: $notes)
                        .frame(minHeight: 120)
                        .padding(12)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color(.separator), lineWidth: 1)
                        )
                    
                    Text("Describe what work was completed, any issues encountered, or important notes")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)
                
                // Work Photos Section
                VStack(alignment: .leading, spacing: 12) {
                    Text("Work Photos")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    // Photo Grid
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                        ForEach(workPhotos.indices, id: \.self) { index in
                            Image(uiImage: workPhotos[index])
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 80, height: 80)
                                .clipped()
                                .cornerRadius(8)
                                .onTapGesture {
                                    workPhotos.remove(at: index)
                                }
                        }
                        
                        // Add Photo Button
                        if workPhotos.count < 6 {
                            Button(action: {
                                showPhotoSourceSelection = true
                            }) {
                                VStack(spacing: 8) {
                                    Image(systemName: "plus")
                                        .font(.title2)
                                    Text("Add")
                                        .font(.caption)
                                }
                                .foregroundColor(.blue)
                                .frame(width: 80, height: 80)
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(8)
                            }
                        }
                    }
                    
                    Text("Tap photos to remove • Maximum 6 photos")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)
                
                // Complete Button
                Button(action: onComplete) {
                    Text("Complete Clock Out")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.red)
                        .cornerRadius(16)
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraImagePicker(sourceType: .camera) { image in
                if workPhotos.count < 6 {
                    workPhotos.append(image)
                }
            }
        }
        .sheet(isPresented: $showImagePicker) {
            MultipleImagePicker { images in
                let remainingSlots = 6 - workPhotos.count
                let imagesToAdd = Array(images.prefix(remainingSlots))
                workPhotos.append(contentsOf: imagesToAdd)
            }
        }
        .actionSheet(isPresented: $showPhotoSourceSelection) {
            ActionSheet(
                title: Text("Add Photos"),
                message: Text("Choose how you'd like to add photos"),
                buttons: [
                    .default(Text("Take Photo")) {
                        showCamera = true
                    },
                    .default(Text("Choose from Library")) {
                        showImagePicker = true
                    },
                    .cancel()
                ]
            )
        }
    }
}

struct ClockOutFlowView_Previews: PreviewProvider {
    static var previews: some View {
        ClockOutFlowView(user: User(
            id: UUID(),
            email: "user@example.com",
            firstName: "John",
            lastName: "Doe",
            role: .employee
        ))
    }
} 