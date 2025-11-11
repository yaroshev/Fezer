import SwiftUI
import PhotosUI

struct TaskDetailsCard: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    @Binding var showGallery: Bool
    @Binding var initialGalleryIndex: Int
    @Binding var selectedPhotoItems: [PhotosPickerItem]
    @Binding var showDocumentPicker: Bool
    @Binding var showCameraPicker: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TabView {
                VStack(alignment: .leading, spacing: 12) {
                    TaskDetailsSection(
                        task: task,
                        viewModel: viewModel,
                        selectedPhotoItems: $selectedPhotoItems,
                        showDocumentPicker: $showDocumentPicker,
                        showCameraPicker: $showCameraPicker,
                        showGallery: $showGallery,
                        initialGalleryIndex: $initialGalleryIndex
                    )
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .tag(0)
                .tabItem { Text("Details") }

                VStack(alignment: .leading, spacing: 12) {
                    TaskChecklistSection(task: task, viewModel: viewModel)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .tag(1)
                .tabItem { Text("Checklist") }

                VStack(alignment: .leading, spacing: 12) {
                    EmbeddedParticipantsSection(task: task)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .tag(2)
                .tabItem { Text("Participants") }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Photos").font(.system(size: 16, weight: .semibold))
                    TaskAttachmentsSection.photosGrid(viewModel, showGallery: $showGallery, initialGalleryIndex: $initialGalleryIndex)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .tag(3)
                .tabItem { Text("Task Log") }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .padding(.vertical, 12)
    }
}


