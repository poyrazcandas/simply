import SwiftUI

@main
struct simplyApp: App {
    @StateObject private var store = TrackerStore()

    init() {
        AppFonts.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup("simply") {
            AppShellView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .background(AppTheme.background)
                .fontDesign(.serif)
                .frame(minWidth: 980, minHeight: 640)
        }
        .defaultSize(width: 1320, height: 860)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Go") {
                Button("Daily") { store.selectedTab = .daily }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Habits") { store.selectedTab = .habits }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Insights") { store.selectedTab = .insights }
                    .keyboardShortcut("3", modifiers: .command)
                Divider()
                Button("Previous Day") { store.shiftDate(-1) }
                    .keyboardShortcut(.leftArrow, modifiers: .command)
                Button("Next Day") { store.shiftDate(1) }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Today") { store.goToToday() }
                    .keyboardShortcut("t", modifiers: .command)
            }
            CommandGroup(after: .saveItem) {
                Button("Export tracker.json…") { store.exportTracker() }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra("simply", systemImage: "circle.grid.2x2") {
            MenuBarStatusView()
                .environmentObject(store)
        }
        .menuBarExtraStyle(.window)
    }
}
