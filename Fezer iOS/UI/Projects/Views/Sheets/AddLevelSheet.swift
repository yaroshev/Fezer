import SwiftUI

struct AddLevelSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var levelName = ""
    @State private var levelDescription = ""
    @State private var selectedFloor = "Select Floor"
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Add New Level")
                        .font(.title)
                        .fontWeight(.bold)
                        .padding(.top, 10)
                    
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Level Name")
                                .font(.headline)
                            TextField("e.g., Ground Floor, Second Floor", text: $levelName)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Description")
                                .font(.headline)
                            TextField("Enter level description (optional)", text: $levelDescription, axis: .vertical)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                                .lineLimit(3...6)
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Floor Number")
                                .font(.headline)
                            Menu(selectedFloor) {
                                Button("Ground Floor") { selectedFloor = "Ground Floor" }
                                Button("1st Floor") { selectedFloor = "1st Floor" }
                                Button("2nd Floor") { selectedFloor = "2nd Floor" }
                                Button("3rd Floor") { selectedFloor = "3rd Floor" }
                                Button("4th Floor") { selectedFloor = "4th Floor" }
                                Button("Basement") { selectedFloor = "Basement" }
                            }
                            .foregroundColor(.blue)
                        }
                    }
                    
                    Spacer(minLength: 40)
                    
                    Button("Add Level") {
                        dismiss()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                    .fontWeight(.semibold)
                }
                .padding(20)
            }
            .navigationTitle("Add Level")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
} 