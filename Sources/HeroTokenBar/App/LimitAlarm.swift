import Foundation

/// Says once that a window is nearly full, then once that it is about to close; and again only after it has started over.
struct LimitAlarm: Codable, Equatable {
    struct Alert: Equatable {
        let group: LimitGroup
        let window: LimitWindow
        let isLast: Bool
    }

    static let first = 80.0
    static let last = 95.0

    /// How far each window was told: 1 nearly full, 2 about to close.
    private(set) var told: [String: Int] = [:]

    /// The one that matters most first. A group that could not be read says nothing new.
    mutating func look(at groups: [LimitGroup]) -> [Alert] {
        var alerts: [Alert] = []
        for group in groups where group.problem == nil {
            for window in group.windows {
                let key = "\(group.id).\(window.id)", step = window.used >= LimitAlarm.last ? 2 : window.used >= LimitAlarm.first ? 1 : 0
                guard step > 0 else {
                    told[key] = nil
                    continue
                }
                guard step > told[key] ?? 0 else { continue }
                told[key] = step
                alerts.append(Alert(group: group, window: window, isLast: step == 2))
            }
        }
        return alerts.sorted { ($0.window.used, $1.window.id) > ($1.window.used, $0.window.id) }
    }
}
