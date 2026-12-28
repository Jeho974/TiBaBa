import ActivityKit
import Foundation
import TiBaBaCore

@MainActor enum ContractionActivityController {
    static func update(runningSince: Date?, samples: [ContractionSample]) {
        let s = ContractionSummary(samples, week: nil, now: .now)
        let state = ContractionAttributes.ContentState(runningSince: runningSince, lastEnd: samples.map(\.end).max(), count: (s.advice == .ended ? 0 : s.count) + (runningSince == nil ? 0 : 1), averageInterval: s.advice == .ended ? nil : s.averageInterval, averageDuration: s.count > 0 && s.advice != .ended ? s.averageDuration : nil)
        let content = ActivityContent(state: state, staleDate: .now.addingTimeInterval(3600))
        if let a = Activity<ContractionAttributes>.activities.first { Task { await a.update(content) } }
        else if runningSince != nil, ActivityAuthorizationInfo().areActivitiesEnabled { _ = try? Activity.request(attributes: ContractionAttributes(startedAt: .now), content: content) }
    }
    static func end() { Task { for a in Activity<ContractionAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } } }
}
