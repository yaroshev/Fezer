import SwiftUI
import MapKit
import CoreLocation

extension MapScreen {
    // Instant creations
    func instantCreateProject(at coord: CLLocationCoordinate2D, address: String?) {
        let nameBase = address?.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let projectName = (nameBase?.isEmpty == false) ? nameBase! : "New Project"
        Task {
            let userId = AuthManager.shared.currentUser?.id ?? UUID()
            let orgId: UUID
            do {
                orgId = try await profileStore.resolvedWorkspaceOrgId()
            } catch {
                #if DEBUG
                print("[MapScreen] resolvedWorkspaceOrgId failed: \(error.localizedDescription)")
                #endif
                return
            }
            guard let obj = try? await Store.shared.createProject(name: projectName, orgId: orgId, location: address, createdBy: userId) else { return }

            // v2 WHERE: append-only row on api.location for the project object (constitution).
            let placement = Loc(
                objectId: obj.id,
                orgId: obj.orgId,
                lat: coord.latitude,
                lng: coord.longitude,
                label: address,
                siteId: nil,
                source: .gps,
                recordedBy: userId
            )
            do {
                try await Store.shared.insert(placement)
            } catch {
                #if DEBUG
                print("[MapScreen] persist project placement (api.location) failed: \(error.localizedDescription)")
                #endif
            }

            let projectId = obj.id
            await MainActor.run {
                if !loadedProjects.contains(where: { $0.id == projectId }) {
                    loadedProjects.append(obj)
                }
                let pin = HomeMapPin(id: projectId, coordinate: coord, kind: .project, project: obj)
                if let idx = homePins.firstIndex(where: { $0.id == projectId }) {
                    homePins[idx] = pin
                } else {
                    homePins.append(pin)
                }
                selectedHomePin = pin
                draftCoordinate = nil
                pendingInitialLocationText = nil
            }

            // Optional legacy map row (api.pins); pin id matches project id for stable identity.
            do {
                try await PinsService.shared.insertPin(
                    id: projectId,
                    pinType: "project",
                    icon: nil,
                    color: nil,
                    location: address,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    createdBy: user.id
                )
            } catch {
                #if DEBUG
                print("[MapScreen] persist project pin failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    func instantCreateTask(at coord: CLLocationCoordinate2D, address: String?) {
        Task {
            do {
                let orgId = try await profileStore.resolvedWorkspaceOrgId()
                guard let userId = AuthManager.shared.currentUser?.id else { return }
                _ = try await Store.shared.createTask(title: "New Task", orgId: orgId, createdBy: userId)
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
                } catch {
                    #if DEBUG
                    print("[MapScreen] persist task pin failed: \(error.localizedDescription)")
                    #endif
                }
            } catch {
                #if DEBUG
                print("[MapScreen] create task failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    func instantCreateSite(at coord: CLLocationCoordinate2D, address: String?) {
        let nameBase = address?.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let siteName = (nameBase?.isEmpty == false) ? nameBase! : "New place"
        Task {
            let orgId: UUID
            do {
                orgId = try await profileStore.resolvedWorkspaceOrgId()
            } catch { return }
            guard let userId = AuthManager.shared.currentUser?.id else { return }
            let obj = Obj.site(name: siteName, orgId: orgId, createdBy: userId)
            do {
                try await Store.shared.insert(obj)
            } catch {
                #if DEBUG
                print("[MapScreen] create site failed: \(error.localizedDescription)")
                #endif
                return
            }
            let placement = Loc(
                objectId: obj.id,
                orgId: obj.orgId,
                lat: coord.latitude,
                lng: coord.longitude,
                label: address,
                siteId: nil,
                source: .gps,
                recordedBy: userId
            )
            do {
                try await Store.shared.insert(placement)
            } catch {
                #if DEBUG
                print("[MapScreen] persist site placement failed: \(error.localizedDescription)")
                #endif
            }
            await MainActor.run {
                let pin = HomeMapPin(id: obj.id, coordinate: coord, kind: .site, project: nil, site: obj)
                homePins.append(pin)
                selectedHomePin = pin
            }
            do {
                try await PinsService.shared.insertPin(
                    id: obj.id,
                    pinType: "site",
                    icon: nil,
                    color: nil,
                    location: address,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    createdBy: user.id
                )
            } catch {
                #if DEBUG
                print("[MapScreen] persist site pin failed: \(error.localizedDescription)")
                #endif
            }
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
            } catch {
                #if DEBUG
                print("[MapScreen] persist inventory pin failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    /// Loads projects + sites for the active profile, then builds pins (projects + V2 sites with `api.location`).
    func reloadMapData() async {
        await MainActor.run { isLoadingMapPins = true }
        defer {
            Task { @MainActor in
                isLoadingMapPins = false
            }
        }
        var scope = profileStore.mapScopeOrgId
        if scope == nil, profileStore.isUserProfile {
            scope = try? await Store.shared.ensurePersonalOrgId()
        }
        let projects: [Obj]
        let sites: [Obj]
        if let orgId = scope {
            projects = (try? await Store.shared.projects(orgId: orgId)) ?? []
            sites = (try? await Store.shared.sites(orgId: orgId)) ?? []
        } else {
            projects = (try? await Store.shared.projects()) ?? []
            sites = (try? await Store.shared.sites()) ?? []
        }
        await MainActor.run {
            loadedProjects = projects
            loadedSites = sites
        }
        await buildMapPins()
    }

    private enum ProjectPinBuild {
        case resolved(HomeMapPin)
        case needsGeocode(project: Obj, address: String)
        case skipped
    }

    func buildMapPins() async {
        let projects = loadedProjects
        let sites = loadedSites
        var pins: [HomeMapPin] = []

        // Parallel: one `currentLocation` per project (network). Geocoding stays serial — CLGeocoder allows one request at a time per instance.
        let projectOutcomes = await withTaskGroup(of: ProjectPinBuild.self, returning: [ProjectPinBuild].self) { group in
            for project in projects {
                group.addTask {
                    if let loc = try? await Store.shared.currentLocation(objectId: project.id),
                       let lat = loc.lat, let lng = loc.lng {
                        let coord = CLLocationCoordinate2D(latitude: lat, longitude: lng)
                        return .resolved(HomeMapPin(id: project.id, coordinate: coord, kind: .project, project: project, site: nil))
                    }
                    guard let raw = project.meta.string("location") else { return .skipped }
                    let address = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !address.isEmpty else { return .skipped }
                    return .needsGeocode(project: project, address: address)
                }
            }
            var collected: [ProjectPinBuild] = []
            for await item in group {
                collected.append(item)
            }
            return collected
        }

        for outcome in projectOutcomes {
            switch outcome {
            case .resolved(let pin):
                pins.append(pin)
            case .needsGeocode(let project, let address):
                let cachedCoord = await MainActor.run { geocodeCache[address] }
                if let cachedCoord {
                    pins.append(HomeMapPin(id: project.id, coordinate: cachedCoord, kind: .project, project: project, site: nil))
                    continue
                }
                if let coord = await geocodeAddress(address) {
                    pins.append(HomeMapPin(id: project.id, coordinate: coord, kind: .project, project: project, site: nil))
                    await MainActor.run { geocodeCache[address] = coord }
                }
            case .skipped:
                break
            }
        }

        let sitePins = await withTaskGroup(of: HomeMapPin?.self, returning: [HomeMapPin].self) { group in
            for site in sites {
                group.addTask {
                    guard let loc = try? await Store.shared.currentLocation(objectId: site.id),
                          let lat = loc.lat, let lng = loc.lng else { return nil }
                    let coord = CLLocationCoordinate2D(latitude: lat, longitude: lng)
                    return HomeMapPin(id: site.id, coordinate: coord, kind: .site, project: nil, site: site)
                }
            }
            var list: [HomeMapPin] = []
            for await pin in group {
                if let pin { list.append(pin) }
            }
            return list
        }
        pins.append(contentsOf: sitePins)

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
