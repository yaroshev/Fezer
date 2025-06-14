import SwiftUI

struct AddTaskSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var taskTitle = ""
    @State private var taskDescription = ""
    @State private var selectedWorker = "Select Worker"
    @State private var showingPhotoPicker = false
    @State private var selectedPhotos: [UIImage] = []
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Create New Task")
                        .font(.title)
                        .fontWeight(.bold)
                        .padding(.top, 10)
                    
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Task Name")
                                .font(.headline)
                            TextField("Enter task name", text: $taskTitle)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Description")
                                .font(.headline)
                            TextField("Enter task description", text: $taskDescription, axis: .vertical)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                                .lineLimit(3...6)
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Assignee")
                                .font(.headline)
                            Menu(selectedWorker) {
                                Button("John Smith") { selectedWorker = "John Smith" }
                                Button("Mike Johnson") { selectedWorker = "Mike Johnson" }
                                Button("Sarah Wilson") { selectedWorker = "Sarah Wilson" }
                                Button("Alex Rodriguez") { selectedWorker = "Alex Rodriguez" }
                                Button("Emma Davis") { selectedWorker = "Emma Davis" }
                            }
                            .foregroundColor(.blue)
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Photos")
                                .font(.headline)
                            
                            Button("Add Photos") {
                                showingPhotoPicker = true
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color(.systemGray5))
                            .foregroundColor(.blue)
                            .cornerRadius(8)
                            .fontWeight(.medium)
                            
                            if !selectedPhotos.isEmpty {
                                Text("\(selectedPhotos.count) photo(s) selected")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    
                    Spacer(minLength: 40)
                    
                    Button("Create Task") {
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
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showingPhotoPicker) {
            PhotoPickerSheet(selectedPhotos: $selectedPhotos)
        }
    }
} 