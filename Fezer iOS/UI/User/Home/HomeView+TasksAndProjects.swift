import SwiftUI
import MapKit
import CoreLocation

extension HomeView {
    func openTask(withId id: UUID) async {
        do {
            let task = try await TaskService.shared.fetchTask(id: id)
            await MainActor.run {
                taskToPush = task
                isNavigatingToTask = true
            }
        } catch {
            await MainActor.run { isNavigatingToTasksList = true }
        }
    }

    // Active Assignment Computation
    func updateActiveAssignmentIfNeeded() async {
        // Ensure projects are loaded so we can resolve project name/location
        if projectManager.projects.isEmpty {
            await projectManager.loadProjects()
        }
        // Choose from ALL active tasks available to me (my + shared)
        let allActiveBase = mergeTasksPreferRichInfo(
            tasksA: tasksOverviewVM.myTasks.filter { $0.status == .active },
            tasksB: tasksOverviewVM.sharedWithMe.filter { $0.status == .active }
        )
        // If user prefers priority view, pick highest priority (urgent/high), else pick earliest due
        var selectedTask: TaskDetailed?
        if assignmentUsePriority {
            let priorityPool = allActiveBase.filter { $0.priority == .urgent || $0.priority == .high }
            if let best = priorityPool.sorted(by: { lhs, rhs in
                if lhs.priority.sortOrder != rhs.priority.sortOrder { return lhs.priority.sortOrder > rhs.priority.sortOrder }
                return (lhs.dueDate ?? Date.distantFuture) < (rhs.dueDate ?? Date.distantFuture)
            }).first {
                selectedTask = best
            } else {
                selectedTask = allActiveBase.sorted { (lhs, rhs) in
                    (lhs.dueDate ?? Date.distantFuture) < (rhs.dueDate ?? Date.distantFuture)
                }.first
            }
        } else {
            selectedTask = allActiveBase.sorted { (lhs, rhs) in
                (lhs.dueDate ?? Date.distantFuture) < (rhs.dueDate ?? Date.distantFuture)
            }.first
        }

        // Enrich shared tasks that may be missing project fields due to RLS/view limitations
        if let task = selectedTask,
           (task.projectName == nil || (task.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)) {
            // Try collaborator-safe shared view first
            if let improved = try? await TaskShareService.shared.fetchSharedTask(taskId: task.id, userId: user.id) {
                selectedTask = improved
            }
            // Fallback to general detailed view if allowed by RLS
            if let current = selectedTask,
               (current.projectName == nil || (current.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)) {
                if let improved = try? await TaskService.shared.fetchTask(id: current.id) {
                    selectedTask = improved
                }
            }
        }

        var resolvedProject: Project? = nil
        if let pid = selectedTask?.projectId {
            resolvedProject = await projectManager.getOrFetchProject(by: pid)
        }
        await MainActor.run {
            if let task = selectedTask {
                let projectName = resolvedProject?.name ?? task.projectName ?? "Project"
                let address: String = {
                    if let project = resolvedProject, let loc = project.location, !loc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return loc
                    }
                    if let projLoc = task.projectLocation, !projLoc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return projLoc
                    }
                    if let taskLoc = task.location, !taskLoc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return taskLoc
                    }
                    return "No location provided"
                }()
                let whenText: String = {
                    if let due = task.formattedDueDate { return "Due: \(due)" }
                    return ""
                }()
                let whatText: String = {
                    if let desc = task.description, !desc.isEmpty { return desc }
                    return task.title
                }()
                activeAssignment = Assignment(
                    id: task.id,
                    projectName: projectName,
                    address: address,
                    taskSummary: whatText,
                    whenText: whenText,
                    isNew: true,
                    taskId: task.id,
                    priority: task.priority
                )
            } else {
                activeAssignment = nil
            }
        }
    }

    // Prefer the version that contains projectName or a non-empty location when duplicates exist
    func mergeTasksPreferRichInfo(tasksA: [TaskDetailed], tasksB: [TaskDetailed]) -> [TaskDetailed] {
        var map: [UUID: TaskDetailed] = [:]
        func chooseBetter(existing: TaskDetailed?, incoming: TaskDetailed) -> TaskDetailed {
            guard let existing = existing else { return incoming }
            let incomingHasProject = incoming.projectName != nil
            let existingHasProject = existing.projectName != nil
            let incomingHasLoc = (incoming.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) || (incoming.location?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            let existingHasLoc = (existing.projectLocation?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) || (existing.location?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            if (incomingHasProject && !existingHasProject) || (incomingHasLoc && !existingHasLoc) {
                return incoming
            }
            return existing
        }
        for t in tasksA { map[t.id] = chooseBetter(existing: map[t.id], incoming: t) }
        for t in tasksB { map[t.id] = chooseBetter(existing: map[t.id], incoming: t) }
        return Array(map.values)
    }

    // Instant creations
    func instantCreateProject(at coord: CLLocationCoordinate2D, address: String?) {
        let nameBase = address?.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let projectName = (nameBase?.isEmpty == false) ? nameBase! : "New Project"
        let newProject = Project(name: projectName, description: nil, location: address, assignedManagerId: nil, isActive: true)
        Task {
            let ok = await projectManager.createProject(newProject)
            if ok {
                await MainActor.run {
                    let pin = HomeMapPin(id: UUID(), coordinate: coord, kind: .project, project: newProject)
                    homePins.append(pin)
                    selectedHomePin = pin
                    draftCoordinate = nil
                    pendingInitialLocationText = nil
                }
                // Persist pin
                do {
                    if let selected = selectedHomePin {
                        try await PinsService.shared.insertPin(
                            id: selected.id,
                            pinType: "project",
                            icon: nil,
                            color: nil,
                            location: address,
                            latitude: coord.latitude,
                            longitude: coord.longitude,
                            createdBy: user.id
                        )
                    }
                } catch {
                    // Non-fatal: log and continue
                    print("Failed to persist project pin: \(error)")
                }
            }
        }
    }

    func instantCreateTask(at coord: CLLocationCoordinate2D, address: String?) {
        let task = FezerTask(title: "New Task", createdBy: user.id, location: address)
        Task {
            do {
                _ = try await TaskService.shared.createTask(task)
                await MainActor.run {
                    let pin = HomeMapPin(id: UUID(), coordinate: coord, kind: .task)
                    homePins.append(pin)
                    selectedHomePin = pin
                }
                do {
                    try await PinsService.shared.insertPin(
                        id: selectedHomePin?.id ?? UUID(),
                        pinType: "task",
                        icon: nil,
                        color: nil,
                        location: address,
                        latitude: coord.latitude,
                        longitude: coord.longitude,
                        createdBy: user.id
                    )
                } catch { print("Failed to persist task pin: \(error)") }
            } catch {
                print("Failed to create task: \(error)")
            }
        }
    }

    func instantCreateTeam(at coord: CLLocationCoordinate2D, address: String?) {
        Task {
            let companies = (try? await CompanySupabaseService.shared.fetchCompanies()) ?? []
            guard companies.count == 1, let companyId = companies.first?.id else { return }
            guard await TeamManager.shared.createTeamInstant(companyId: companyId) != nil else { return }
            await MainActor.run {
                let pin = HomeMapPin(id: UUID(), coordinate: coord, kind: .team)
                homePins.append(pin)
                selectedHomePin = pin
            }
            do {
                try await PinsService.shared.insertPin(
                    id: selectedHomePin?.id ?? UUID(),
                    pinType: "team",
                    icon: nil,
                    color: nil,
                    location: address,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    createdBy: user.id
                )
            } catch { print("Failed to persist team pin: \(error)") }
        }
    }

    func instantCreateInventoryPin(at coord: CLLocationCoordinate2D, address: String?) {
        let pinId = UUID()
        let pin = HomeMapPin(id: pinId, coordinate: coord, kind: .inventory)
        homePins.append(pin)
        selectedHomePin = pin
        Task {
            do {
                try await PinsService.shared.insertPin(
                    id: pinId,
                    pinType: "inventory",
                    icon: nil,
                    color: nil,
                    location: address,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    createdBy: user.id
                )
            } catch { print("Failed to persist inventory pin: \(error)") }
        }
    }

    func buildProjectPins() async {
        let projects = projectManager.projects
        var pins: [HomeMapPin] = []

        for project in projects {
            guard let address = project.location, !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            if let cached = geocodeCache[address] {
                pins.append(HomeMapPin(id: UUID(), coordinate: cached, kind: .project, project: project))
                continue
            }

            if let coord = await geocodeAddress(address) {
                pins.append(HomeMapPin(id: UUID(), coordinate: coord, kind: .project, project: project))
                await MainActor.run { geocodeCache[address] = coord }
            }
        }

        await MainActor.run { homePins = pins }
    }

    func geocodeAddress(_ address: String) async -> CLLocationCoordinate2D? {
        await withCheckedContinuation { continuation in
            var hasResumed = false

            // Fallback timeout to avoid leaking continuation if geocoder never calls back
            DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) {
                if !hasResumed {
                    hasResumed = true
                    geocoder.cancelGeocode()
                    continuation.resume(returning: nil)
                }
            }

            geocoder.geocodeAddressString(address) { placemarks, _ in
                if hasResumed { return }
                hasResumed = true
                let coord = placemarks?.first?.location?.coordinate
                continuation.resume(returning: coord)
            }
        }
    }
}


