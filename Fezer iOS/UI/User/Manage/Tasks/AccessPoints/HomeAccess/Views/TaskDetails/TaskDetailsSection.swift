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
            if let companyName = task.companyName {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Company", systemImage: "building.2.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.purple)
                    Text(companyName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            if let projectName = task.projectName {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Project", systemImage: "folder.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.blue)
                    Text(projectName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            if let startDate = task.startDate {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Start date", systemImage: "calendar.badge.plus")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.blue)
                    Text(viewModel.formattedDate(startDate))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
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
            if let spatialLabel = task.spatialLabel, !spatialLabel.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Location", systemImage: task.locationId != nil ? "mappin.circle.fill" : "mappin")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(task.locationId != nil ? .green : .red)
                    if let path = task.locationPath, !path.isEmpty {
                        Text(path)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(2)
                    } else {
                        Text(spatialLabel)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.primary)
                    }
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
    @State private var isExpanded = false
    @State private var selectedParticipant: TaskParticipant?
    @State private var participantToShowProfile: TaskParticipant?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "person.2.fill").foregroundColor(.blue)
                        Text("Participants").font(.system(size: 16, weight: .semibold))
                        Spacer()
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                }
                .buttonStyle(.plain)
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
                if isExpanded {
                    VStack(spacing: 8) {
                        ForEach(vm.participants) { participant in
                            ParticipantCard(participant: participant) {
                                selectedParticipant = participant
                            }
                        }
                    }
                } else {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { isExpanded = true }
                    } label: {
                        HStack(spacing: -8) {
                            ForEach(vm.participants.prefix(8)) { participant in
                                ParticipantAvatarCircle(participant: participant)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 8)
        .onAppear { Task { await vm.load(taskId: task.id) } }
        .background(
            Group {
                if let p = participantToShowProfile, let uid = p.userId {
                    NavigationLink(
                        destination: ProfileView(user: User(id: uid, email: p.email ?? "", role: .user)),
                        isActive: Binding(
                            get: { participantToShowProfile != nil },
                            set: { if !$0 { participantToShowProfile = nil } }
                        )
                    ) { EmptyView() }
                }
            }
        )
        .confirmationDialog("Contact \(selectedParticipant?.displayName ?? "")", isPresented: Binding(
            get: { selectedParticipant != nil },
            set: { if !$0 { selectedParticipant = nil } }
        ), titleVisibility: .visible) {
            if let p = selectedParticipant {
                if let email = p.email, !email.isEmpty {
                    Button("Email") {
                        if let url = URL(string: "mailto:\(email)") {
                            UIApplication.shared.open(url)
                        }
                        selectedParticipant = nil
                    }
                }
                if let phone = p.phoneNumber, !phone.isEmpty {
                    Button("Call") {
                        let tel = phone.filter { $0.isNumber || $0 == "+" }
                        if let url = URL(string: "tel:\(tel)") {
                            UIApplication.shared.open(url)
                        }
                        selectedParticipant = nil
                    }
                }
                if p.userId != nil {
                    Button("View Profile") {
                        participantToShowProfile = p
                        selectedParticipant = nil
                    }
                }
                Button("Cancel", role: .cancel) { selectedParticipant = nil }
            }
        }
    }
}

private struct ParticipantAvatarCircle: View {
    let participant: TaskParticipant
    private var initials: String {
        let parts = participant.displayName.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(participant.displayName.prefix(2)).uppercased().isEmpty ? "?" : String(participant.displayName.prefix(2)).uppercased()
    }
    var body: some View {
        Group {
            if let url = participant.avatarUrl, !url.isEmpty {
                AsyncImageView(url: url, size: 36, cornerRadius: 18)
            } else {
                Circle()
                    .fill(Color.blue.opacity(0.15))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Text(initials)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.blue)
                    )
            }
        }
        .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 2))
    }
}

private struct ParticipantCard: View {
    let participant: TaskParticipant
    let onTap: () -> Void
    private var initials: String {
        let parts = participant.displayName.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(participant.displayName.prefix(2)).uppercased().isEmpty ? "?" : String(participant.displayName.prefix(2)).uppercased()
    }
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Group {
                    if let url = participant.avatarUrl, !url.isEmpty {
                        AsyncImageView(url: url, size: 44, cornerRadius: 22)
                    } else {
                        Circle()
                            .fill(Color.blue.opacity(0.15))
                            .frame(width: 44, height: 44)
                            .overlay(
                                Text(initials)
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(.blue)
                            )
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(participant.displayName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                    if let email = participant.email {
                        Text(email).font(.caption).foregroundColor(.secondary)
                    }
                    if let phone = participant.phoneNumber, !phone.isEmpty {
                        Text(phone).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }
}

