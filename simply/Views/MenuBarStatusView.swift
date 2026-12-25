import AppKit
import SwiftUI

struct MenuBarStatusView: View {
    @EnvironmentObject private var store: TrackerStore

    private var log: DailyLog { store.displayLog(for: store.todayKey) }
    private var completedIds: Set<String> { Set(log.completedHabitIds) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(log.rest ? "Today is a rest day" : "Today")
                .font(.headline)
            ForEach(Categories.order, id: \.self) { category in
                let progress = DailyProgress.getBlockProgress(
                    habits: store.habits,
                    category: category,
                    completedIds: completedIds,
                    fullTime: DateKeys.isFullTimeDay(store.todayKey)
                )
                HStack {
                    Circle()
                        .fill(progress.isComplete && progress.hasHabits ? AppTheme.palette(.emerald) : AppTheme.blockAccent(category))
                        .frame(width: 8, height: 8)
                    Text(Categories.labels[category] ?? category.rawValue)
                    Spacer()
                    Text(progress.hasHabits ? progress.quotaHint : "—")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            Divider()
            Button("Open simply") {
                NSApp.activate(ignoringOtherApps: true)
                store.selectedTab = .daily
                store.goToToday()
            }
            Button("Export tracker.json…") {
                store.exportTracker()
            }
        }
        .padding(12)
        .frame(width: 260)
    }
}
