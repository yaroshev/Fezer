import Foundation
import Supabase
import SwiftUI

@MainActor
class AICommandExecutor {
    static let shared = AICommandExecutor()

    private let taskService = TaskService.shared
    private let supabase = SupabaseService.shared.supabaseClient

    private init() {}

    func execute(_ command: AICommand) async throws -> String {
        debugLog("[AI][exec] command=\(command.type.rawValue) parameters=\(command.parameters)")
        switch command.type {
        case .createProject:
            return try await createProject(command)
        case .createTask:
            return try await createTask(command)
        case .assignTask:
            return try await assignTask(command)
        case .listProjects:
            return try await listProjects(command)
        case .listTasks:
            return try await listTasks(command)
        case .completeTask:
            return try await completeTask(command)
        case .updateTask:
            return try await updateTask(command)
        case .deleteTask:
            return try await deleteTask(command)
        case .listTools:
            return try await listTools(command)
        case .listSupplies:
            return try await listSupplies(command)
        case .getTaskDetail:
            return try await getTaskDetail(command)
        case .getProjectDetail:
            return try await getProjectDetail(command)
        case .taskInventory:
            return try await taskInventory(command)
        case .createNote:
            return try await createNote(command)
        case .createCompany:
            return try await createCompany(command)
        case .updateCompany:
            return try await updateCompany(command)
        case .unknown:
            if let answer = command.parameters["answer"] as? String, !answer.isEmpty {
                return answer
            }
            return "I can manage your projects, tasks, tools, and supplies. Just ask naturally — like \"list my tasks\" or \"how many tools do I have?\""
        }
    }

    // MARK: - Create

    private func createProject(_ command: AICommand) async throws -> String {
        guard let name = command.parameters["name"] as? String else {
            debugLog("[AI][exec] createProject missing name")
            return "I need a project name to create a project."
        }

        let location = command.parameters["location"] as? String
        let description = command.parameters["description"] as? String

        guard let currentUser = AuthManager.shared.currentUser else {
            debugLog("[AI][exec] createProject no current user")
            return "You need to be logged in to create a project."
        }

        let store = Store.shared
        let orgId = try await store.ensurePersonalOrgId()
        try await store.createProject(
            name: name, orgId: orgId,
            description: description, location: location,
            createdBy: currentUser.id
        )
        debugLog("[AI][exec] project created: \(name)")

        let locationText = location.map { " at \($0)" } ?? ""
        return "Created project \"\(name)\"\(locationText)."
    }

    private func createTask(_ command: AICommand) async throws -> String {
        guard let title = command.parameters["title"] as? String else {
            debugLog("[AI][exec] createTask missing title")
            return "I need a task title to create a task."
        }

        guard let currentUser = AuthManager.shared.currentUser else {
            debugLog("[AI][exec] createTask no current user")
            return "You need to be logged in to create a task."
        }

        var projectId: UUID? = nil
        if let projectName = command.parameters["project"] as? String {
            let projects = try await Store.shared.projects()
            if let project = projects.first(where: { $0.name.localizedCaseInsensitiveContains(projectName) }) {
                projectId = project.id
                debugLog("[AI][exec] createTask matched project by name: \(project.name)")
            } else {
                debugLog("[AI][exec] createTask could not find project by name: \(projectName)")
                return "I couldn't find a project named \"\(projectName)\". Please specify an existing project."
            }
        } else if let projectAddress = command.parameters["projectAddress"] as? String {
            let projects = try await Store.shared.projects()
            if let project = projects.first(where: { ($0.meta.string("location") ?? "").localizedCaseInsensitiveContains(projectAddress) }) {
                projectId = project.id
                debugLog("[AI][exec] createTask matched project by address: \(projectAddress)")
            } else {
                debugLog("[AI][exec] createTask could not find project by address: \(projectAddress)")
                return "I couldn't find a project at \"\(projectAddress)\". Please specify an existing project."
            }
        }

        // AI often emits non-standard keys like `unit/location`. Collect aliases and, if the free-form
        // location can't be matched to a persisted LocationRecord, fold it into the description so it
        // isn't silently dropped.
        let rawDescription = command.parameters["description"] as? String
        let unitLocation = (command.parameters["unit/location"] as? String)
            ?? (command.parameters["location"] as? String)
            ?? (command.parameters["locationName"] as? String)
            ?? (command.parameters["unit"] as? String)
        var description = rawDescription
        if let loc = unitLocation?.trimmingCharacters(in: .whitespacesAndNewlines), !loc.isEmpty {
            let locNote = "Location: \(loc)"
            if let d = description?.trimmingCharacters(in: .whitespacesAndNewlines), !d.isEmpty {
                description = "\(d)\n\(locNote)"
            } else {
                description = locNote
            }
        }
        let priority = command.parameters["priority"] as? String ?? "medium"
        let dueDateString = command.parameters["dueDate"] as? String

        let taskPriority: FezerTaskPriority
        switch priority.lowercased() {
        case "extreme": taskPriority = .extreme
        case "urgent", "high": taskPriority = .urgent
        case "low": taskPriority = .low
        default: taskPriority = .medium
        }

        var dueDateParsed: Date? = nil
        if let dueDateString = dueDateString {
            dueDateParsed = ISO8601DateFormatter().date(from: dueDateString)
        }

        let store = Store.shared
        let orgId = try await store.ensurePersonalOrgId()
        let created = try await store.createTask(
            title: title,
            orgId: orgId,
            description: description,
            priority: taskPriority,
            status: .upcoming,
            projectId: projectId,
            dueDate: dueDateParsed,
            createdBy: currentUser.id
        )
        debugLog("[AI][exec] task created: \(title) id=\(created.id)")

        if let personName = command.parameters["person"] as? String {
            if let assignedUserId = try? await findUserId(byName: personName) {
                try await store.assignTask(created.id, to: assignedUserId, by: currentUser.id)
                let displayName = try await getUserDisplayName(userId: assignedUserId)
                debugLog("[AI][exec] task assigned to \(displayName)")
                let projectText = projectId != nil ? " in the project" : ""
                return "Created task \"\(title)\"\(projectText) and assigned it to \(displayName)."
            }
            debugLog("[AI][exec] createTask could not find assignee: \(personName)")
            let projectText = projectId != nil ? " in the project" : ""
            return "Created task \"\(title)\"\(projectText). Could not find person \"\(personName)\" to assign."
        }

        let projectText = projectId != nil ? " in the project" : ""
        return "Created task \"\(title)\"\(projectText)."
    }

    private func assignTask(_ command: AICommand) async throws -> String {
        guard let taskTitle = command.parameters["task"] as? String,
              let personName = command.parameters["person"] as? String else {
            debugLog("[AI][exec] assignTask missing task/person")
            return "I need a task title and person name to assign a task."
        }

        guard let currentUser = AuthManager.shared.currentUser else {
            debugLog("[AI][exec] assignTask no current user")
            return "You need to be logged in."
        }

        let tasks = try await taskService.fetchVisibleTasks(for: currentUser.id, includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskTitle) }) else {
            debugLog("[AI][exec] assignTask task not found: \(taskTitle)")
            return "I couldn't find a task named \"\(taskTitle)\"."
        }

        guard let assignedUserId = try? await findUserId(byName: personName) else {
            debugLog("[AI][exec] assignTask assignee not found: \(personName)")
            return "I couldn't find a person named \"\(personName)\"."
        }

        try await Store.shared.assignTask(task.id, to: assignedUserId, by: currentUser.id)

        let displayName = try await getUserDisplayName(userId: assignedUserId)
        debugLog("[AI][exec] assignTask success: \(task.title) -> \(displayName)")
        return "Assigned \"\(task.title)\" to \(displayName)."
    }

    // MARK: - Read (List)

    private func listProjects(_ command: AICommand) async throws -> String {
        let projects = try await Store.shared.projects()
        if projects.isEmpty {
            return "You have no projects yet. Say \"Create a project called [name]\" to get started."
        }
        let lines = projects.prefix(15).map { p in
            let loc = p.displayLocation
            let active = p.isProjectActive ? "Active" : "Inactive"
            return "• \(p.name) — \(loc) (\(active))"
        }
        let more = projects.count > 15 ? "\n…and \(projects.count - 15) more." : ""
        return "You have \(projects.count) project(s):\n\(lines.joined(separator: "\n"))\(more)"
    }

    private func listTasks(_ command: AICommand) async throws -> String {
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to see tasks."
        }

        let includeCompleted = (command.parameters["includeCompleted"] as? Bool) ?? false
        let tasks: [TaskDetailed]

        if let projectName = command.parameters["project"] as? String {
            let projects = try await Store.shared.projects()
            guard let project = projects.first(where: { $0.name.localizedCaseInsensitiveContains(projectName) }) else {
                return "I couldn't find a project named \"\(projectName)\"."
            }
            tasks = try await taskService.fetchVisibleTasks(for: currentUser.id, projectId: project.id, includeCompleted: includeCompleted)
        } else {
            tasks = try await taskService.fetchVisibleTasks(for: currentUser.id, includeCompleted: includeCompleted)
        }

        if tasks.isEmpty {
            return "No tasks found."
        }

        let lines = tasks.prefix(12).map { t in
            let assignee = t.assignedFullName ?? "unassigned"
            let address = t.projectLocation ?? ""
            let location = t.locationPath ?? t.locationName ?? ""
            var line = "• \(t.title) (\(t.status.displayName))"
            if !address.isEmpty { line += " — \(address)" }
            if !location.isEmpty { line += ", \(location)" }
            line += " → \(assignee)"
            return line
        }
        let more = tasks.count > 12 ? "\n…and \(tasks.count - 12) more." : ""
        return "Here are your tasks (\(tasks.count)):\n\(lines.joined(separator: "\n"))\(more)"
    }

    // MARK: - Tools & Supplies

    private func listTools(_ command: AICommand) async throws -> String {
        let store = Store.shared
        let allTools = try await store.tools(limit: 100)

        var filtered = allTools
        if let search = command.parameters["search"] as? String, !search.isEmpty {
            filtered = allTools.filter { $0.name.localizedCaseInsensitiveContains(search) || ($0.categoryName ?? "").localizedCaseInsensitiveContains(search) }
        }
        if let category = command.parameters["category"] as? String, !category.isEmpty {
            filtered = filtered.filter { ($0.categoryName ?? "").localizedCaseInsensitiveContains(category) }
        }

        if filtered.isEmpty {
            if let search = command.parameters["search"] as? String {
                return "No tools found matching \"\(search)\"."
            }
            return "You have no tools in your inventory."
        }

        let lines = filtered.prefix(15).map { t in
            let status = t.itemStatus.rawValue.capitalized
            let cat = t.categoryName ?? "Uncategorized"
            let bundle = t.bundleName.map { " | \($0)" } ?? ""
            return "• \(t.name) — \(status) | \(cat)\(bundle)"
        }
        let more = filtered.count > 15 ? "\n…and \(filtered.count - 15) more." : ""
        return "Tools (\(filtered.count)):\n\(lines.joined(separator: "\n"))\(more)"
    }

    private func listSupplies(_ command: AICommand) async throws -> String {
        let store = Store.shared
        let allSupplies = try await store.supplies(limit: 100)

        var filtered = allSupplies
        if let search = command.parameters["search"] as? String, !search.isEmpty {
            filtered = allSupplies.filter { $0.name.localizedCaseInsensitiveContains(search) }
        }

        if filtered.isEmpty {
            return "No supplies found."
        }

        let lines = filtered.prefix(15).map { s in
            "• \(s.name) — \(s.quantityDisplay)"
        }
        let more = filtered.count > 15 ? "\n…and \(filtered.count - 15) more." : ""
        return "Supplies (\(filtered.count)):\n\(lines.joined(separator: "\n"))\(more)"
    }

    // MARK: - Detail Views

    private func getTaskDetail(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "Which task do you want details on?"
        }

        guard let userId = AuthManager.shared.currentUser?.id else {
            return "You need to be logged in."
        }

        let tasks = try await Store.shared.visibleTasks(userId: userId, includeCompleted: true, limit: 100)
        guard let task = tasks.first(where: { $0.name.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task matching \"\(taskRef)\"."
        }

        var projectAddress = task.projectLocation ?? ""
        if projectAddress.isEmpty, let pid = task.projectId {
            if let project = try? await Store.shared.object(id: pid) {
                projectAddress = project.displayLocation
            }
        }

        var lines: [String] = []
        lines.append("**\(task.name)**")
        lines.append("Status: \(task.taskStatus.displayName) | Priority: \(task.taskPriority.rawValue.capitalized)")

        if let desc = task.taskDescription, !desc.isEmpty {
            lines.append("Description: \(desc)")
        }

        let projectInfo = task.projectName ?? "No project"
        if !projectAddress.isEmpty {
            lines.append("Project: \(projectInfo) — \(projectAddress)")
        } else {
            lines.append("Project: \(projectInfo)")
        }

        let location = task.locationPath ?? task.locationName ?? ""
        if !location.isEmpty {
            lines.append("Location: \(location)")
        }

        if let assignee = task.assignedFullName {
            lines.append("Assigned to: \(assignee)")
        }

        if let due = task.dueDate {
            lines.append("Due: \(Formatters.dateTimeShort.string(from: due))")
        }

        if let materials = task.materialsNeeded, !materials.isEmpty {
            lines.append("Materials needed: \(materials)")
        }

        if let safety = task.safetyRequirements, !safety.isEmpty {
            lines.append("Safety: \(safety)")
        }

        let allocations = try await Store.shared.taskInventoryAllocations(taskId: task.id)
        if !allocations.isEmpty {
            let toolNames = allocations.prefix(8).map(\.name).joined(separator: ", ")
            lines.append("Allocated tools/supplies: \(toolNames)")
        }

        return lines.joined(separator: "\n")
    }

    private func getProjectDetail(_ command: AICommand) async throws -> String {
        guard let projectRef = command.parameters["project"] as? String else {
            return "Which project do you want details on?"
        }

        let projects = try await Store.shared.projects()
        guard let project = projects.first(where: { $0.name.localizedCaseInsensitiveContains(projectRef) }) else {
            return "I couldn't find a project matching \"\(projectRef)\"."
        }

        var lines: [String] = []
        lines.append("**\(project.name)**")
        lines.append("Address: \(project.displayLocation)")
        lines.append("Status: \(project.isProjectActive ? "Active" : "Inactive")")

        if let desc = project.meta.string("description"), !desc.isEmpty {
            lines.append("Description: \(desc)")
        }

        let tasks = try await taskService.fetchTasks(projectId: project.id, includeCompleted: false)
        lines.append("Open tasks: \(tasks.count)")

        if !tasks.isEmpty {
            let urgent = tasks.filter { $0.priority == .urgent || $0.priority == .extreme }
            if !urgent.isEmpty {
                lines.append("Urgent/Extreme: \(urgent.count)")
            }
            let overdue = tasks.filter { t in
                if let due = t.dueDate { return Date() > due }
                return false
            }
            if !overdue.isEmpty {
                lines.append("Overdue: \(overdue.count)")
            }

            lines.append("\nTop tasks:")
            for t in tasks.prefix(5) {
                let assignee = t.assignedFullName ?? "unassigned"
                lines.append("  • \(t.title) (\(t.status.displayName)) → \(assignee)")
            }
        }

        return lines.joined(separator: "\n")
    }

    private func taskInventory(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "Which task do you want inventory for?"
        }

        guard let userId = AuthManager.shared.currentUser?.id else {
            return "You need to be logged in."
        }

        let tasks = try await Store.shared.visibleTasks(userId: userId, includeCompleted: true, limit: 100)
        guard let task = tasks.first(where: { $0.name.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task matching \"\(taskRef)\"."
        }

        let allocations = try await Store.shared.taskInventoryAllocations(taskId: task.id)
        if allocations.isEmpty {
            let materials = task.materialsNeeded ?? ""
            if !materials.isEmpty {
                return "No tools/supplies allocated to \"\(task.name)\" yet, but materials needed: \(materials)"
            }
            return "No tools or supplies allocated to \"\(task.name)\"."
        }

        let lines = allocations.prefix(15).map { item in
            let type = item.type == ObjectRecord.typeTool ? "Tool" : "Supply"
            return "• \(item.name) (\(type))"
        }
        return "Inventory for \"\(task.name)\":\n\(lines.joined(separator: "\n"))"
    }

    // MARK: - Update

    private func completeTask(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "I need a task title to complete."
        }

        guard let userId = AuthManager.shared.currentUser?.id else {
            return "You need to be logged in."
        }

        let tasks = try await taskService.fetchVisibleTasks(for: userId, includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task named \"\(taskRef)\"."
        }

        let hoursLogged = command.parameters["hoursLogged"] as? Double
        try await taskService.completeTask(id: task.id, hoursLogged: hoursLogged)
        return "Marked \"\(task.title)\" as completed."
    }

    private func updateTask(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "I need a task title to update."
        }

        guard let userId = AuthManager.shared.currentUser?.id else {
            return "You need to be logged in."
        }

        let tasks = try await taskService.fetchVisibleTasks(for: userId, includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task named \"\(taskRef)\"."
        }

        var newTitle = task.title
        var newStatus = task.status
        var newAssignedTo = task.assignedTo

        if let t = command.parameters["title"] as? String { newTitle = t }
        if let s = command.parameters["status"] as? String {
            if let st = FezerTaskStatus(rawValue: s.lowercased()) {
                newStatus = st
            } else {
                newStatus = FezerTaskStatus.fromLegacyStatus(s)
            }
        }
        if let personName = command.parameters["person"] as? String,
           let userId = try? await findUserId(byName: personName) {
            newAssignedTo = userId
        }

        let taskToUpdate = FezerTask(
            id: task.id,
            title: newTitle,
            description: task.description,
            categoryId: task.categoryId,
            projectId: task.projectId,
            priority: task.priority,
            status: newStatus,
            assignedTo: newAssignedTo,
            assignedTeams: [],
            createdBy: task.createdBy,
            dueDate: task.dueDate,
            completedAt: task.completedAt,
            estimatedHours: task.estimatedHours,
            actualHours: task.actualHours,
            progress: task.progress,
            location: task.location,
            safetyRequirements: task.safetyRequirements,
            materialsNeeded: task.materialsNeeded,
            dependencies: task.dependencies,
            instructions: nil,
            templateId: nil,
            createdAt: task.createdAt,
            updatedAt: task.updatedAt,
            isActive: task.isActive
        )

        _ = try await taskService.updateTask(taskToUpdate)
        return "Updated task \"\(task.title)\"."
    }

    private func deleteTask(_ command: AICommand) async throws -> String {
        guard let taskRef = command.parameters["task"] as? String else {
            return "I need a task title to delete."
        }

        guard let userId = AuthManager.shared.currentUser?.id else {
            return "You need to be logged in."
        }

        let tasks = try await taskService.fetchVisibleTasks(for: userId, includeCompleted: true)
        guard let task = tasks.first(where: { $0.title.localizedCaseInsensitiveContains(taskRef) }) else {
            return "I couldn't find a task named \"\(taskRef)\"."
        }

        try await taskService.deleteTask(id: task.id)
        return "Deleted task \"\(task.title)\"."
    }

    // MARK: - Notes (clipboard)

    /// Creates a `note`-typed object the scratchpad syncs on next open. AI routes here when the user asks to "jot / note / capture / add to clipboard" and the content is observational, not execution.
    private func createNote(_ command: AICommand) async throws -> String {
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to create a note."
        }
        let title = (command.parameters["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let bodyRaw = (command.parameters["body"] as? String) ?? (command.parameters["content"] as? String) ?? ""
        let bodyTrimmed = bodyRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        if (title?.isEmpty ?? true) && bodyTrimmed.isEmpty {
            return "I need either a title or body to create a note."
        }

        let orgId = try await resolveCurrentWorkspaceOrgId()

        let effectiveTitle: String = {
            if let t = title, !t.isEmpty { return t }
            // Derive a short title from the first body line (clamped).
            let first = bodyTrimmed.split(separator: "\n").first.map(String.init) ?? ""
            let short = first.trimmingCharacters(in: .whitespaces)
            return String(short.prefix(60))
        }()

        let lines: [ScratchpadLine]
        if bodyTrimmed.isEmpty {
            lines = [ScratchpadLine()]
        } else {
            lines = bodyTrimmed
                .split(separator: "\n", omittingEmptySubsequences: false)
                .map { raw -> ScratchpadLine in
                    let text = String(raw)
                    let trimmed = text.trimmingCharacters(in: .whitespaces)
                    // Markdown-style bullets become bullet rows; `- [ ]` becomes todo; else plain.
                    if trimmed.hasPrefix("- [ ] ") || trimmed.hasPrefix("* [ ] ") {
                        return ScratchpadLine(text: String(trimmed.dropFirst(6)), depth: 0, listStyle: .todo)
                    }
                    if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("* [x] ") {
                        return ScratchpadLine(text: String(trimmed.dropFirst(6)), depth: 0, listStyle: .todo, isDone: true)
                    }
                    if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                        return ScratchpadLine(text: String(trimmed.dropFirst(2)), depth: 0, listStyle: .bullet)
                    }
                    return ScratchpadLine(text: text, depth: 0, listStyle: .plain)
                }
        }

        let note = try await Store.shared.createNote(
            title: effectiveTitle,
            orgId: orgId,
            lines: lines,
            createdBy: currentUser.id
        )
        debugLog("[AI][exec] note created: \(effectiveTitle) id=\(note.id)")

        return "Saved to clipboard: \"\(effectiveTitle)\"."
    }

    // MARK: - Companies

    private func createCompany(_ command: AICommand) async throws -> String {
        guard let name = (command.parameters["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else {
            return "I need a company name."
        }
        guard let currentUser = AuthManager.shared.currentUser else {
            return "You need to be logged in to create a company."
        }
        let company = try await CompanySupabaseService.shared.createCompany(name: name, createdBy: currentUser.id)
        debugLog("[AI][exec] company created: \(company.name) id=\(company.id)")
        return "Created company \"\(company.name)\"."
    }

    private func updateCompany(_ command: AICommand) async throws -> String {
        guard let reference = (command.parameters["company"] as? String ?? command.parameters["name"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !reference.isEmpty else {
            return "I need the name of the company to update."
        }

        let orgs = try await Store.shared.orgs()
        guard let org = orgs
            .filter({ !$0.slug.hasPrefix("personal-") })
            .first(where: { $0.name.localizedCaseInsensitiveContains(reference) })
        else {
            return "I couldn't find a company matching \"\(reference)\"."
        }

        let memberCount = (try? await Store.shared.members(orgId: org.id).count) ?? 0
        var company = org.toCompany(memberCount: memberCount)

        var changed = false
        if let v = (command.parameters["newName"] as? String ?? command.parameters["rename"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty {
            company.name = v; changed = true
        }
        if let v = (command.parameters["statement"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !v.isEmpty {
            company.statement = v; changed = true
        }
        if let v = (command.parameters["address"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !v.isEmpty {
            company.address = v; changed = true
        }
        if let v = (command.parameters["phone"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !v.isEmpty {
            company.phone = v; changed = true
        }
        if let v = (command.parameters["website"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !v.isEmpty {
            company.website = v; changed = true
        }
        if let v = (command.parameters["email"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !v.isEmpty {
            company.email = v; changed = true
        }

        guard changed else {
            return "Nothing to update on \"\(company.name)\"."
        }

        try await CompanySupabaseService.shared.updateCompany(company)
        debugLog("[AI][exec] company updated: \(company.name) id=\(company.id)")
        return "Updated company \"\(company.name)\"."
    }

    private func resolveCurrentWorkspaceOrgId() async throws -> UUID {
        // Try the active workspace (company context) first — it matches what the user sees in the UI — else personal.
        if let orgId = try? await ProfileContextStore.shared.resolvedWorkspaceOrgId() {
            return orgId
        }
        return try await Store.shared.ensurePersonalOrgId()
    }

    // MARK: - Helpers

    private func findUserId(byName name: String) async throws -> UUID {
        let response = try await supabase
            .schema("api")
            .from("users")
            .select("id")
            .or("first_name.ilike.%\(name)%,last_name.ilike.%\(name)%,email.ilike.%\(name)%")
            .limit(5)
            .execute()

        guard let arr = try? JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
              let first = arr.first,
              let idStr = first["id"] as? String,
              let uuid = UUID(uuidString: idStr) else {
            throw AIError.executionFailed("User not found: \(name)")
        }
        return uuid
    }

    private func getUserDisplayName(userId: UUID) async throws -> String {
        let response = try await supabase
            .schema("api")
            .from("users")
            .select("first_name, last_name")
            .eq("id", value: userId.uuidString)
            .single()
            .execute()

        if let data = try? JSONSerialization.jsonObject(with: response.data) as? [String: Any] {
            let first = (data["first_name"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            let last = (data["last_name"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            let full = "\(first) \(last)".trimmingCharacters(in: .whitespaces)
            return full.isEmpty ? "User" : full
        }
        return "User"
    }
}

// MARK: - Models

struct AICommand {
    let type: AICommandType
    let parameters: [String: Any]

    enum AICommandType: String, Codable {
        case createProject
        case createTask
        case assignTask
        case listProjects
        case listTasks
        case completeTask
        case updateTask
        case deleteTask
        case listTools
        case listSupplies
        case getTaskDetail
        case getProjectDetail
        case taskInventory
        case createNote
        case createCompany
        case updateCompany
        case unknown
    }

    init(type: AICommandType, parameters: [String: Any]) {
        self.type = type
        self.parameters = parameters
    }

    init(payload: AICommandPayload) {
        self.type = AICommandType(rawValue: payload.type) ?? .unknown
        self.parameters = payload.parameters.mapValues(\.foundationValue)
    }

    var payload: AICommandPayload {
        AICommandPayload(
            type: type.rawValue,
            parameters: parameters.mapValues { JSONValue.fromFoundation($0) }
        )
    }
}

enum AIError: LocalizedError {
    case invalidCommand
    case executionFailed(String)
    /// Transient server-side failure (HTTP 5xx / 429 / network). Callers surface a "try again" message instead of guessing.
    case serviceUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .invalidCommand:
            return "Invalid command format."
        case .executionFailed(let message):
            return "Command execution failed: \(message)"
        case .serviceUnavailable(let message):
            return message
        }
    }
}

private extension JSONValue {
    static func fromFoundation(_ value: Any) -> JSONValue {
        switch value {
        case let v as JSONValue:
            return v
        case let v as String:
            return .string(v)
        case let v as UUID:
            return .string(v.uuidString)
        case let v as Int:
            return .number(Double(v))
        case let v as Double:
            return .number(v)
        case let v as Bool:
            return .bool(v)
        case let v as [String: Any]:
            return .object(v.mapValues { fromFoundation($0) })
        case let v as [Any]:
            return .array(v.map { fromFoundation($0) })
        default:
            return .null
        }
    }

    var foundationValue: Any {
        switch self {
        case .string(let value):
            return value
        case .number(let value):
            return value
        case .bool(let value):
            return value
        case .null:
            return NSNull()
        case .array(let values):
            return values.map(\.foundationValue)
        case .object(let values):
            return values.mapValues(\.foundationValue)
        }
    }
}
