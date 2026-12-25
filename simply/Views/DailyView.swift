import SwiftUI

struct DailyView: View {
    @EnvironmentObject private var store: TrackerStore

    private var log: DailyLog { store.displayLog(for: store.selectedDateKey) }
    private var completedIds: Set<String> { Set(log.completedHabitIds) }
    private var grouped: [HabitCategory: [Habit]] { Categories.groupHabitsByCategory(store.habits) }
    private var fullTime: Bool { DailyProgress.isLogFullTime(log) }
    @State private var calendarOpen = false
    @State private var visibleMonth = DateKeys.startOfMonth(DateKeys.formatDateKey(Date()))

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DateNavigator(
                date: store.selectedDateKey,
                todayKey: store.todayKey,
                saving: store.saving,
                savedFlash: store.savedFlash,
                streak: DailyProgress.computeCompleteDayCount(habits: store.habits, logs: store.logs),
                rest: log.rest,
                habits: store.habits,
                logs: store.logs,
                onDateChange: { store.changeDate(to: $0) },
                onRestChange: { store.setRest($0) },
                onOpenCalendar: {
                    visibleMonth = DateKeys.startOfMonth(store.selectedDateKey)
                    calendarOpen.toggle()
                }
            )

            let yesterdayPlan = store.previousDayPlan(for: store.selectedDateKey)
            if !yesterdayPlan.isEmpty {
                YesterdayPlanBanner(plan: yesterdayPlan)
            }

            if log.rest {
                RestDayBanner()
            }

            GeometryReader { geo in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if Features.dailyProgress, !store.habits.isEmpty {
                            progressRow(width: geo.size.width)
                        }
                        habitRow(width: geo.size.width)
                    }
                    .padding(.bottom, 8)
                    .opacity(log.rest ? 0.55 : 1)
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                .clipped()
            }

            if Features.dailyReflection {
                DailyReflectionCard(
                    highlight: log.highlight,
                    rating: log.rating,
                    nextDayPlan: log.nextDayPlan,
                    rest: log.rest,
                    onHighlight: { store.setHighlight($0) },
                    onRating: { store.setRating($0) },
                    onNextDayPlan: { store.setNextDayPlan($0) }
                )
            }
        }
        .onKeyPress(.leftArrow) {
            store.shiftDate(-1)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            store.shiftDate(1)
            return .handled
        }
        .overlay(alignment: .topLeading) {
            if calendarOpen {
                MonthLogCalendar(
                    monthKey: visibleMonth,
                    selectedDate: store.selectedDateKey,
                    todayKey: store.todayKey,
                    habits: store.habits,
                    logs: store.logs,
                    onMonthChange: { visibleMonth = $0 },
                    onPick: { key in
                        store.changeDate(to: key)
                        calendarOpen = false
                    },
                    onClose: { calendarOpen = false }
                )
                .padding(.top, 92)
                .padding(.leading, 8)
                .zIndex(30)
            }
        }
    }

    private func columnWidth(_ category: HabitCategory, totalWidth: CGFloat) -> CGFloat {
        let unit = (totalWidth - DailyGrid.spacing * 3) / DailyGrid.totalUnits
        return category == .dayActivities ? unit * DailyGrid.boosterRatio : unit
    }

    private func progressRow(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily Progress")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.mutedText)
            HStack(alignment: .top, spacing: DailyGrid.spacing) {
                ForEach(Categories.order, id: \.self) { cat in
                    let progress = DailyProgress.getBlockProgress(
                        habits: store.habits,
                        category: cat,
                        completedIds: completedIds,
                        fullTime: fullTime
                    )
                    ProgressMiniCard(category: cat, progress: progress)
                        .frame(width: columnWidth(cat, totalWidth: width), alignment: .top)
                }
            }
        }
    }

    private func habitRow(width: CGFloat) -> some View {
        let wide = width >= 980
        return Group {
            if wide {
                HStack(alignment: .top, spacing: DailyGrid.spacing) {
                    ForEach(Categories.order, id: \.self) { cat in
                        blockColumn(cat)
                            .frame(width: columnWidth(cat, totalWidth: width), alignment: .top)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: DailyGrid.spacing) {
                    ForEach(Categories.order, id: \.self) { cat in
                        blockColumn(cat)
                    }
                }
            }
        }
    }

    private func blockColumn(_ category: HabitCategory) -> some View {
        let habits = grouped[category] ?? []
        let done = habits.filter { completedIds.contains($0.id) }.count
        let extraCompleteTodos = category == .dayActivities && Features.todoCalendar
        let extraPlanned = category == .night && Features.dailyProgress
        return HabitBlockCard(
            category: category,
            habits: habits,
            completedIds: completedIds,
            doneLabel: habits.isEmpty ? nil : "\(done)/\(habits.count)",
            showCompleteTodos: extraCompleteTodos,
            showPlannedNextDay: extraPlanned,
            twoColumn: category == .dayActivities,
            onToggle: { store.toggleHabit($0) }
        )
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private enum DailyGrid {
    static let spacing: CGFloat = 12
    static let boosterRatio: CGFloat = 1.3
    static let totalUnits: CGFloat = 4.3
}

struct DateNavigator: View {
    var date: String
    var todayKey: String
    var saving: Bool
    var savedFlash: Bool
    var streak: Int
    var rest: Bool
    var habits: [Habit]
    var logs: [String: DailyLog]
    var onDateChange: (String) -> Void
    var onRestChange: (Bool) -> Void
    var onOpenCalendar: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Daily")
                    .font(.stoic( 11, weight: .semibold))
                    .tracking(1.6)
                    .textCase(.uppercase)
                    .foregroundStyle(AppTheme.primary.opacity(0.75))
                Button(action: onOpenCalendar) {
                    HStack(spacing: 8) {
                        Image(systemName: "calendar")
                            .foregroundStyle(AppTheme.primary)
                        Text(DateKeys.formatDisplayDate(date, today: todayKey))
                            .font(.stoic( 22, weight: .semibold))
                            .lineLimit(1)
                        if Features.dailyProgress {
                            Text("\(streak) perfect")
                                .font(.stoic( 13, weight: .semibold).monospacedDigit())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(AppTheme.palette(.emerald).opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(AppTheme.palette(.emerald).opacity(0.4), lineWidth: 1)
                                )
                                .foregroundStyle(Color(red: 0.72, green: 0.96, blue: 0.82))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppTheme.secondary.opacity(0.85), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(AppTheme.primary.opacity(0.4), lineWidth: 2)
                    )
                }
                .buttonStyle(.plain)
            }
            Spacer()
            HStack(spacing: 10) {
                Button(rest ? "Rest day" : "Mark rest") {
                    onRestChange(!rest)
                }
                .buttonStyle(.plain)
                .font(.stoic( 13, weight: .semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background((rest ? AppTheme.mutedText : AppTheme.secondary).opacity(rest ? 0.28 : 1), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.border, lineWidth: 2)
                )
                .help(rest ? "This day is marked as rest" : "Mark this day as rest so it does not count as a miss")

                HStack(spacing: 8) {
                    Text(saving ? "Saving…" : (savedFlash ? "Saved" : " "))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppTheme.mutedText)
                        .frame(width: 56, alignment: .trailing)
                        .opacity(saving || savedFlash ? 1 : 0)
                    navButton("chevron.left") { onDateChange(DateKeys.addDays(date, -1)) }
                    Button("Today") { onDateChange(todayKey) }
                        .buttonStyle(.plain)
                        .font(.stoic( 13, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(AppTheme.primary.opacity(date == todayKey ? 0.12 : 0.22), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(AppTheme.primary.opacity(0.5), lineWidth: 2)
                        )
                        .disabled(date == todayKey)
                    navButton("chevron.right") { onDateChange(DateKeys.addDays(date, 1)) }
                }
                .padding(6)
                .background(AppTheme.muted.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(14)
        .chromeCard()
    }

    private func navButton(_ image: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.stoic( 14, weight: .bold))
                .frame(width: 32, height: 32)
                .background(AppTheme.secondary, in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(AppTheme.primary.opacity(0.45), lineWidth: 2)
                )
        }
        .buttonStyle(.plain)
    }
}

struct HabitBlockCard: View {
    var category: HabitCategory
    var habits: [Habit]
    var completedIds: Set<String>
    var doneLabel: String?
    var showCompleteTodos: Bool
    var showPlannedNextDay: Bool
    var twoColumn: Bool
    var onToggle: (String) -> Void

    private var accent: Color { AppTheme.blockAccent(category) }
    private var icon: String {
        switch category {
        case .morning: return "sun.max.fill"
        case .dayActivities: return "bolt.heart.fill"
        case .dayHabits: return "arrow.triangle.2.circlepath"
        case .night: return "moon.fill"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: icon)
                    .font(.stoic( 16, weight: .semibold))
                    .foregroundStyle(accent)
                Text(Categories.labels[category] ?? category.rawValue)
                    .font(.stoic( 16, weight: .semibold))
                    .foregroundStyle(AppTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                if let doneLabel {
                    Text(doneLabel)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AppTheme.mutedText)
                }
            }
            if showCompleteTodos {
                specialRow(
                    id: SpecialHabitID.completeTodos,
                    title: "Complete To-Do’s",
                    icon: "checklist"
                )
            }
            if showPlannedNextDay {
                specialRow(
                    id: SpecialHabitID.plannedNextDay,
                    title: SpecialHabitID.plannedNextDayTitle,
                    icon: "calendar"
                )
            }
            if habits.isEmpty {
                Text(dailyEmptyMessage)
                    .font(.callout)
                    .foregroundStyle(AppTheme.mutedText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(style: StrokeStyle(lineWidth: 1, dash: [5]))
                            .foregroundStyle(AppTheme.border)
                    )
            } else if twoColumn {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(habits) { habit in
                        HabitCheckRow(habit: habit, checked: completedIds.contains(habit.id), onToggle: onToggle)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(habits) { habit in
                        HabitCheckRow(habit: habit, checked: completedIds.contains(habit.id), onToggle: onToggle)
                    }
                }
            }
        }
        .timeBlockCard(accent)
    }

    private var dailyEmptyMessage: String {
        switch category {
        case .morning: return "No morning habits yet."
        case .dayActivities: return "No day boosters yet."
        case .dayHabits: return "No day habits yet. Add them in the Habits tab."
        case .night: return "No night habits yet."
        }
    }

    private func specialRow(id: String, title: String, icon: String) -> some View {
        let checked = completedIds.contains(id)
        let color = checked ? AppTheme.palette(.emerald) : Color.red
        return Button {
            onToggle(id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: checked ? "checkmark.square.fill" : "square")
                    .foregroundStyle(color)
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.stoic( 13, weight: .semibold))
                    .foregroundStyle(checked ? Color(red: 0.72, green: 0.96, blue: 0.82) : Color(red: 0.98, green: 0.75, blue: 0.75))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(color.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [6]))
            )
        }
        .buttonStyle(.plain)
    }
}

struct HabitCheckRow: View {
    var habit: Habit
    var checked: Bool
    var onToggle: (String) -> Void

    var body: some View {
        Button {
            onToggle(habit.id)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: checked ? "checkmark.square.fill" : "square")
                    .font(.stoic( 16, weight: .semibold))
                    .foregroundStyle(checked ? AppTheme.primary : AppTheme.mutedText)
                Text(habit.title)
                    .font(.stoic( 15, weight: .medium))
                    .strikethrough(checked, color: AppTheme.mutedText.opacity(0.5))
                    .foregroundStyle(checked ? AppTheme.mutedText : AppTheme.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(checked ? AppTheme.primary.opacity(0.16) : AppTheme.secondary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(checked ? AppTheme.primary.opacity(0.5) : AppTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct ProgressMiniCard: View {
    var category: HabitCategory
    var progress: DailyProgress.BlockProgress

    private var accent: Color {
        if progress.isComplete && progress.hasHabits { return AppTheme.palette(.emerald) }
        if category == .dayActivities, progress.todosChecked == false { return .red }
        if category == .night, progress.plannedNextDayChecked == false { return .red }
        return AppTheme.blockAccent(category)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Categories.labels[category] ?? "")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(accent)
                Spacer()
                if progress.hasHabits {
                    Text(progressCaption(progress))
                        .font(.caption.monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text("—").foregroundStyle(AppTheme.mutedText).font(.caption)
                }
            }
            if progress.hasHabits, progress.total > 0 {
                Text(progress.quotaHint)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.mutedText)
            }
            if category == .night, Features.dailyProgress {
                Text(progress.plannedNextDayChecked == true ? "Next day planned" : "Plan next day to close")
                    .font(.caption2)
                    .foregroundStyle(progress.plannedNextDayChecked == true ? AppTheme.palette(.emerald) : Color.red.opacity(0.9))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppTheme.muted)
                    Capsule()
                        .fill(accent)
                        .frame(width: geo.size.width * CGFloat(progress.hasHabits ? progress.percent : 0) / 100)
                }
            }
            .frame(height: 6)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: [accent.opacity(0.18), AppTheme.card], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(accent.opacity(0.55), lineWidth: 2)
        )
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func progressCaption(_ progress: DailyProgress.BlockProgress) -> String {
        if progress.isComplete {
            return "\(progress.display) · Done"
        }
        return "\(progress.completed)/\(max(progress.total, progress.required)) · \(progress.percent)%"
    }
}

struct YesterdayPlanBanner: View {
    var plan: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sunrise")
                .foregroundStyle(AppTheme.palette(.amber))
            VStack(alignment: .leading, spacing: 2) {
                Text("From last night")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.mutedText)
                Text(plan)
                    .font(.stoic(15, weight: .medium))
                    .foregroundStyle(AppTheme.text)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(AppTheme.palette(.amber).opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppTheme.palette(.amber).opacity(0.35), lineWidth: 1)
        )
    }
}

struct RestDayBanner: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "moon.zzz")
                .foregroundStyle(AppTheme.mutedText)
            Text("Rest day. This one stays out of streaks and Insights.")
                .font(.stoic(14, weight: .medium))
                .foregroundStyle(AppTheme.mutedText)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(AppTheme.muted.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct MonthLogCalendar: View {
    var monthKey: String
    var selectedDate: String
    var todayKey: String
    var habits: [Habit]
    var logs: [String: DailyLog]
    var onMonthChange: (String) -> Void
    var onPick: (String) -> Void
    var onClose: () -> Void

    private let weekdays = ["M", "T", "W", "T", "F", "S", "S"]

    private var weeks: [[Int?]] {
        let blanks = DateKeys.leadingBlanksMondayFirst(monthKey)
        let days = DateKeys.daysInMonth(monthKey)
        var cells: [Int?] = Array(repeating: nil, count: blanks) + (1...days).map { Optional($0) }
        while cells.count % 7 != 0 { cells.append(nil) }
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<($0 + 7)]) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    onMonthChange(DateKeys.addMonths(monthKey, -1))
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.plain)
                Spacer()
                Text(DateKeys.monthTitle(monthKey))
                    .font(.stoic(15, weight: .semibold))
                Spacer()
                Button {
                    onMonthChange(DateKeys.addMonths(monthKey, 1))
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.plain)
                Button("Close", action: onClose)
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.mutedText)
            }

            HStack(spacing: 6) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, day in
                    Text(day)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.mutedText)
                        .frame(maxWidth: .infinity)
                }
            }

            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 6) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        if let day {
                            dayCell(day)
                        } else {
                            Color.clear
                                .frame(maxWidth: .infinity)
                                .frame(height: 32)
                        }
                    }
                }
                .frame(height: 32)
            }

            HStack(spacing: 12) {
                legend("Logged", AppTheme.primary)
                legend("Perfect", AppTheme.palette(.emerald))
                legend("Rest", AppTheme.mutedText)
            }
            .font(.caption2)
            .foregroundStyle(AppTheme.mutedText)
        }
        .padding(12)
        .frame(width: 320)
        .fixedSize(horizontal: false, vertical: true)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
    }

    private func dayCell(_ day: Int) -> some View {
        let key = DateKeys.dayKey(monthKey: monthKey, day: day)
        let mark = DailyProgress.dayMark(habits: habits, log: logs[key])
        return Button {
            onPick(key)
        } label: {
            VStack(spacing: 3) {
                Text("\(day)")
                    .font(.stoic(12, weight: key == selectedDate ? .semibold : .regular))
                Circle()
                    .fill(markColor(mark))
                    .frame(width: 5, height: 5)
                    .opacity(mark == .empty ? 0 : 1)
            }
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(key == selectedDate ? AppTheme.primary.opacity(0.28) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(key == todayKey ? AppTheme.primary.opacity(0.7) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Day \(day)")
    }

    private func markColor(_ mark: DailyProgress.DayMark) -> Color {
        switch mark {
        case .empty: return .clear
        case .partial: return AppTheme.primary
        case .complete: return AppTheme.palette(.emerald)
        case .rest: return AppTheme.mutedText
        }
    }

    private func legend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title)
        }
    }
}

struct DailyReflectionCard: View {
    var highlight: String
    var rating: Int?
    var nextDayPlan: String
    var rest: Bool
    var onHighlight: (String) -> Void
    var onRating: (Int) -> Void
    var onNextDayPlan: (String) -> Void

    private var amber: Color { AppTheme.palette(.amber) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(amber)
                    .frame(width: 28, height: 28)
                    .background(amber.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(amber.opacity(0.45), lineWidth: 1)
                    )
                Text("Daily Reflection")
                    .font(.stoic(16, weight: .semibold))
                    .foregroundStyle(AppTheme.text)
                Spacer(minLength: 0)
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: Binding(get: { highlight }, set: onHighlight))
                            .font(.body)
                            .foregroundStyle(AppTheme.text)
                            .scrollContentBackground(.hidden)
                            .padding(6)
                        if highlight.isEmpty {
                            Text(rest ? "Anything worth noting…" : "Best moment today…")
                                .foregroundStyle(AppTheme.mutedText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 14)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 64, maxHeight: 80)
                    .background(AppTheme.secondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(amber.opacity(0.35), lineWidth: 1)
                    )

                    TextField("One line for tomorrow…", text: Binding(get: { nextDayPlan }, set: onNextDayPlan))
                        .textFieldStyle(.plain)
                        .font(.stoic(14))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(AppTheme.secondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(AppTheme.border.opacity(0.8), lineWidth: 1)
                        )
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Day Rating")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppTheme.text)
                        Spacer()
                        if let rating {
                            Text("\(rating)")
                                .font(.stoic(24, weight: .semibold))
                                .foregroundStyle(amber)
                            + Text("/10")
                                .font(.caption)
                                .foregroundStyle(AppTheme.mutedText)
                        } else {
                            Text("—")
                                .font(.stoic(24, weight: .semibold))
                                .foregroundStyle(AppTheme.mutedText)
                        }
                    }
                    HStack(spacing: 4) {
                        ForEach(1...10, id: \.self) { value in
                            Button {
                                onRating(value)
                            } label: {
                                Text("\(value)")
                                    .font(.stoic(11, weight: .semibold).monospacedDigit())
                                    .frame(maxWidth: .infinity, minHeight: 26)
                                    .background(
                                        rating == value ? amber.opacity(0.35) : AppTheme.muted,
                                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    )
                                    .foregroundStyle(rating == value ? AppTheme.text : AppTheme.mutedText)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack {
                        Text("Rough")
                        Spacer()
                        Text("Amazing")
                    }
                    .font(.caption)
                    .foregroundStyle(AppTheme.mutedText)
                    if rating == nil {
                        Text("Tap a number when you have a rating.")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.mutedText)
                    }
                }
                .padding(12)
                .frame(width: 280)
                .background(AppTheme.secondary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(AppTheme.border.opacity(0.8), lineWidth: 1)
                )
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [amber.opacity(0.16), AppTheme.card, AppTheme.card],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(amber.opacity(0.45), lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
    }
}
