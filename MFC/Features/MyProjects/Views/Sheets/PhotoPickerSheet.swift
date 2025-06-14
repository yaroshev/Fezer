import SwiftUI

struct PhotoPickerSheet: View {
    @Binding var selectedPhotos: [UIImage]
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Add Photos")
                    .font(.title)
                    .fontWeight(.bold)
                    .padding(.top, 10)
                
                VStack(spacing: 16) {
                    Button("Take Photo") {
                        // Handle camera action
                        dismiss()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                    .fontWeight(.semibold)
                    
                    Button("Choose from Library") {
                        // Handle photo library action
                        dismiss()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color(.systemGray5))
                    .foregroundColor(.blue)
                    .cornerRadius(12)
                    .fontWeight(.semibold)
                }
                
                Spacer()
            }
            .padding(20)
            .navigationTitle("Photo Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
} 