//
//  TaskDeepLinkLoaderView.swift
//  Fezer
//

import SwiftUI

struct TaskDeepLinkLoaderView: View {
    let taskId: UUID
    var openParticipantPermissionsOnAppear: Bool = false
    var onDismiss: () -> Void
    @State private var task: TaskDetailed?
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading task…").padding()
                } else if let task = task {
                    TaskDetailSheet(
                        task: task,
                        onTaskUpdate: { onDismiss() },
                        openParticipantPermissionsOnAppear: openParticipantPermissionsOnAppear
                    )
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle").foregroundColor(.orange)
                        Text("Task not found or no access").foregroundColor(.secondary)
                        Button("Close") { onDismiss() }
                    }.padding()
                }
            }
            .navigationTitle("Task")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task { await load() }
    }

    private func load() async {
        defer { isLoading = false }
        guard AuthManager.shared.currentUser != nil else {
            task = nil
            return
        }
        do {
            if let obj = try await Store.shared.object(id: taskId), obj.type == V2ObjectType.task.rawValue {
                task = obj.asTaskDetailed()
            } else {
                task = nil
            }
        } catch {
            task = nil
        }
    }
}
