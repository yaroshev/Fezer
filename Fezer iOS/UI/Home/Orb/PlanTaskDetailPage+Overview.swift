import SwiftUI

extension PlanTaskDetailPage {
    // MARK: - Header

    var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                Group {
                    if planCanEditTaskDescription {
                        if isEditingTitle {
                            TextField("Task title", text: $titleDraft, axis: .vertical)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.primary)
                                .lineLimit(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .focused($titleFieldFocused)
                                .submitLabel(.done)
                                .onSubmit { titleFieldFocused = false }
                        } else {
                            Text(planTitleDisplayLine)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(planTitleForeground)
                                .lineLimit(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    titleDraft = task.name
                                    isEditingTitle = true
                                    DispatchQueue.main.async {
                                        titleFieldFocused = true
                                    }
                                }
                        }
                    } else {
                        Text(task.name)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if planCanEditTaskDescription, isEditingTitle {
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        Task { await commitPlanTitle() }
                    } label: {
                        Group {
                            if savingTitle {
                                ProgressView()
                                    .scaleEffect(0.85)
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 28))
                            }
                        }
                        .foregroundStyle(tint)
                        .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .disabled(savingTitle)
                    .accessibilityLabel("Save title")
                }
            }

            let sub = subtitle
            if !sub.isEmpty {
                Text(sub)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }

    // MARK: - What needs to happen

    var planTitleDisplayLine: String {
        let t = task.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Tap to add title…" : t
    }

    var planTitleForeground: Color {
        let t = task.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? .secondary : .primary
    }

    var whatNeedsToHappenSection: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                if planCanEditTaskDescription {
                    if isEditingWork {
                        TextEditor(text: $workDraft)
                            .font(.system(size: 14, weight: .medium))
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 120)
                            .padding(.trailing, 36)
                            .focused($workFieldFocused)
                    } else {
                        Text(workDisplayLine)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(workBodyForeground)
                            .lineLimit(12)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                workDraft = task.taskDescription ?? ""
                                isEditingWork = true
                                DispatchQueue.main.async {
                                    workFieldFocused = true
                                }
                            }
                    }
                } else {
                    Text(workDisplayLine)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(workBodyForeground)
                        .lineLimit(12)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if planCanEditTaskDescription, isEditingWork {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    Task { await commitWorkDescription() }
                } label: {
                    Group {
                        if savingWork {
                            ProgressView()
                                .scaleEffect(0.85)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 28))
                        }
                    }
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .disabled(savingWork)
                .accessibilityLabel("Save")
                .padding(.trailing, 4)
                .padding(.bottom, 4)
            }
        }
    }

    var workDisplayLine: String {
        let t = task.taskDescription?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return t.isEmpty ? "Tap to add details…" : t
    }

    var workBodyForeground: Color {
        let t = task.taskDescription?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return t.isEmpty ? .secondary : .primary
    }

    func commitPlanTitle() async {
        let trimmed = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            await MainActor.run {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
            return
        }
        await MainActor.run { savingTitle = true }
        do {
            guard var obj = try await Store.shared.object(id: task.id) else {
                await MainActor.run { savingTitle = false }
                return
            }
            if trimmed == obj.name.trimmingCharacters(in: .whitespacesAndNewlines) {
                await MainActor.run {
                    savingTitle = false
                    isEditingTitle = false
                    titleFieldFocused = false
                }
                return
            }
            obj.name = trimmed
            obj.updatedAt = .now
            try await Store.shared.update(obj)
            await MainActor.run {
                savingTitle = false
                isEditingTitle = false
                titleFieldFocused = false
            }
        } catch {
            await MainActor.run {
                savingTitle = false
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
    }

    func commitWorkDescription() async {
        let trimmed = workDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        await MainActor.run { savingWork = true }
        do {
            guard var obj = try await Store.shared.object(id: task.id) else {
                await MainActor.run { savingWork = false }
                return
            }
            obj.taskDescription = trimmed.isEmpty ? nil : trimmed
            obj.updatedAt = .now
            try await Store.shared.update(obj)
            await MainActor.run {
                savingWork = false
                isEditingWork = false
                workFieldFocused = false
            }
        } catch {
            await MainActor.run {
                savingWork = false
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
    }

    var subtitle: String {
        let p = task.projectName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return p
    }
}
