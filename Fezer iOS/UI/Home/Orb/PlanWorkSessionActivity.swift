import Foundation

// MARK: - Pair work session start comments with end (`hoursLogged` + `work_session`)

/// Shared by **Plan → Who** and **Plan task cards** (expected start / end vs actuals).
enum PlanWorkSessionActivityBuilder {
    struct Row: Identifiable {
        let id: UUID
        let start: Evt
        let end: Evt?
        var actorId: UUID? { start.actorId }
    }

    /// Open sessions only (no ended rows) — **Plan → Who** shows who is active now, not past session history.
    static func activeRowsOnly(from events: [Evt]) -> [Row] {
        rows(from: events).filter { $0.end == nil }
    }

    /// Pairs **work session start** comments with the next **work session end** (`hoursLogged` + `work_session`) per actor.
    static func rows(from events: [Evt]) -> [Row] {
        let sorted = events.sorted { $0.occurredAt < $1.occurredAt }
        var pending: [Evt] = []
        var closed: [(Evt, Evt)] = []
        for e in sorted {
            if e.isWorkSessionStartComment {
                pending.append(e)
                continue
            }
            if e.updateDisplay == .workSession, e.actorId != nil {
                let aid = e.actorId!
                if let idx = pending.lastIndex(where: { $0.actorId == aid }) {
                    let s = pending.remove(at: idx)
                    closed.append((s, e))
                }
            }
        }
        var out: [Row] = []
        for (s, end) in closed {
            out.append(Row(id: s.id, start: s, end: end))
        }
        for s in pending {
            out.append(Row(id: s.id, start: s, end: nil))
        }
        out.sort { $0.start.occurredAt > $1.start.occurredAt }
        return out
    }
}
