import Foundation

struct SectionCluster: Identifiable {
    let id: Int
    let groupIndices: [Int]
}

func buildSectionClusters(keys: [String], collapsedKeys: Set<String>) -> [SectionCluster] {
    var clusters: [SectionCluster] = []
    var collapsedRun: [Int] = []
    for i in keys.indices {
        if collapsedKeys.contains(keys[i]) {
            collapsedRun.append(i)
        } else {
            if !collapsedRun.isEmpty {
                clusters.append(SectionCluster(id: collapsedRun[0], groupIndices: collapsedRun))
                collapsedRun = []
            }
            clusters.append(SectionCluster(id: i, groupIndices: [i]))
        }
    }
    if !collapsedRun.isEmpty {
        clusters.append(SectionCluster(id: collapsedRun[0], groupIndices: collapsedRun))
    }
    return clusters
}
