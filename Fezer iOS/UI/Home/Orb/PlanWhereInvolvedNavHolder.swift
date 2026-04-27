import SwiftUI

/// Drill-down navigation for **Where** step; footer **Back** pops levels.
@MainActor
final class WhereInvolvedNavHolder: ObservableObject {
    @Published var nav: WhereNav
    @Published var projects: [Obj] = []
    @Published var allSites: [Obj] = []

    init() {
        let store = ProfileContextStore.shared
        if let company = store.umbrellaWorkspaceCompany {
            nav = .companyProjects(company)
        } else {
            nav = .pickCompany
        }
    }

    @discardableResult
    func tryPopFooterBack() -> Bool {
        let workspaceCompany = ProfileContextStore.shared.umbrellaWorkspaceCompany
        switch nav {
        case .pickCompany:
            return false
        case .companyProjects(let company):
            if let w = workspaceCompany, w.id == company.id {
                return false
            }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            projects = []
            nav = .pickCompany
            return true
        case .projectLocations(let company, let project, let drillParent):
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if let drillParent {
                let up = allSites.first(where: { $0.id == drillParent })?.parentSiteId
                nav = .projectLocations(company, project, up)
            } else {
                allSites = []
                nav = .companyProjects(company)
            }
            return true
        }
    }

    func applyInitialNav(companies: [Company]) {
        let focus = ProfileContextStore.shared.umbrellaWorkspaceCompany
        if let focus {
            if let match = companies.first(where: { $0.id == focus.id }) {
                nav = .companyProjects(match)
            } else {
                nav = .companyProjects(focus)
            }
        } else {
            nav = .pickCompany
        }
    }

    func resetFromProfile() {
        projects = []
        allSites = []
        let store = ProfileContextStore.shared
        if let company = store.umbrellaWorkspaceCompany {
            nav = .companyProjects(company)
        } else {
            nav = .pickCompany
        }
    }
}

enum WhereNav: Equatable {
    case pickCompany
    case companyProjects(Company)
    case projectLocations(Company, Obj, UUID?)

    var isPickCompany: Bool {
        if case .pickCompany = self { return true }
        return false
    }
}
