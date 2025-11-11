import SwiftUI
import PhotosUI

struct TaskDetailsSection: View {
    let task: TaskDetailed
    @ObservedObject var viewModel: TaskDetailViewModel
    @Binding var selectedPhotoItems: [PhotosPickerItem]
    @Binding var showDocumentPicker: Bool
    @Binding var showCameraPicker: Bool
    @Binding var showGallery: Bool
    @Binding var initialGalleryIndex: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill").foregroundColor(.blue)
                Text("Details")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
            }
            if let description = task.description, !description.isEmpty {
                Text(description)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            taskDetailsGrid
                .padding(.top, 2)
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
    }

    private var taskDetailsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), alignment: .leading),
            GridItem(.flexible(), alignment: .leading)
        ], spacing: 16) {
            if let dueDate = task.dueDate {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Due date", systemImage: task.isOverdue ? "clock.badge.exclamationmark.fill" : "clock.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(task.isOverdue ? .red : .orange)
                    Text(viewModel.formattedDate(dueDate))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(task.isOverdue ? .red : .primary)
                }
            }
            if let categoryName = task.categoryName {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Category", systemImage: task.categoryIcon ?? "folder.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.blue)
                    Text(categoryName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            if let location = task.location, !location.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Location", systemImage: "mappin.circle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.red)
                    Text(location)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Embedded participants section (inline)
struct EmbeddedParticipantsSection: View {
    let task: TaskDetailed
    @StateObject private var vm = TaskParticipantsViewModel()
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "person.2.fill").foregroundColor(.blue)
                Text("Participants").font(.system(size: 16, weight: .semibold))
                Spacer()
                NavigationLink(destination: TaskParticipantsSheet(task: task)) {
                    Image(systemName: "person.badge.plus").font(.title3)
                }
            }
            if vm.isLoading {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.9).tint(.blue)
                    Text("Loading participants...")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            } else if vm.participants.isEmpty {
                Text("No accepted participants yet")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(vm.participants) { participant in
                            ParticipantChip(participant: participant)
                        }
                    }
                    .padding(.vertical, 2)
                    .padding(.horizontal, 12)
                }
                .scrollClipDisabled()
            }
        }
        .padding(.horizontal, 8)
        .onAppear { Task { await vm.load(taskId: task.id) } }
        // Navigation pushes; no sheet presentation
    }
}

private struct ParticipantChip: View {
    let participant: TaskParticipant
    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(LinearGradient(gradient: Gradient(colors: [.blue.opacity(0.8), .blue]), startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 32, height: 32)
                .overlay(Text(String(participant.displayName.prefix(1))).foregroundColor(.white).font(.system(size: 13, weight: .semibold)))
            Text(participant.displayName)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 1, x: 0, y: 1)
    }
}

