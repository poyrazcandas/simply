import Foundation

struct HabitImpact: Identifiable {
    var habitId: String
    var title: String
    var category: HabitCategory
    var avgRatingWhenCompleted: Double?
    var avgRatingWhenMissed: Double?
    var impact: Double?
    var completedDays: Int
    var missedDays: Int
    var hasEnoughData: Bool
    var id: String { habitId }
}

struct TimeBlockImpact: Identifiable {
    var category: HabitCategory
    var label: String
    var avgRating: Double?
    var blockCompleteDays: Int
    var eligibleDays: Int
    var habitCount: Int
    var id: HabitCategory { category }
}

struct HabitStreakStats: Identifiable {
    var habitId: String
    var title: String
    var category: HabitCategory
    var currentStreak: Int
    var bestStreak: Int
    var neverMissTwice: Bool
    var id: String { habitId }
}

struct WeeklyRecap {
    var start: String
    var end: String
    var loggedDays: Int
    var restDays: Int
    var perfectDays: Int
    var averageRating: Double?
    var strongestHabit: String?
    var blockHits: [(HabitCategory, Int)]
}

struct HighlightEntry: Identifiable {
    var date: String
    var highlight: String
    var rating: Int?
    var rest: Bool
    var id: String { date }
}

struct InsightsPayload {
    var habitImpacts: [HabitImpact]
    var timeBlockImpacts: [TimeBlockImpact]
    var habitStreaks: [HabitStreakStats]
    var perfectDayCount: Int
    var totalLoggedDays: Int
    var today: String
    var weeklyRecap: WeeklyRecap
    var highlights: [HighlightEntry]
}

enum Insights {
    static func compute(_ data: TrackerData, today: String = DateKeys.formatDateKey(Date())) -> InsightsPayload {
        let habits = data.habits
        let logs = data.logs
        let ratedLogs = logs.values.filter { $0.hasRating && !$0.rest }
        let sortedDates = logs.keys.sorted()

        var streaks = habits.map { habit in
            HabitStreakStats(
                habitId: habit.id,
                title: habit.title,
                category: habit.category,
                currentStreak: currentStreak(habitId: habit.id, logs: logs, today: today),
                bestStreak: bestStreak(habitId: habit.id, sortedDates: sortedDates, logs: logs),
                neverMissTwice: neverMissTwice(habitId: habit.id, logs: logs, today: today)
            )
        }
        streaks.sort { $0.currentStreak > $1.currentStreak }

        let impacts = habitImpacts(habits: habits, ratedLogs: Array(ratedLogs))

        return InsightsPayload(
            habitImpacts: impacts,
            timeBlockImpacts: timeBlockImpacts(habits: habits, ratedLogs: Array(ratedLogs)),
            habitStreaks: streaks,
            perfectDayCount: ratedLogs.filter { DailyProgress.isPerfectDay(habits: habits, log: $0) }.count,
            totalLoggedDays: ratedLogs.count,
            today: today,
            weeklyRecap: weeklyRecap(habits: habits, logs: logs, impacts: impacts, today: today),
            highlights: highlightEntries(logs: logs)
        )
    }

    static func impactLabel(_ impact: Double?) -> String {
        guard let impact else { return "Not enough data" }
        if impact > 0.5 { return "Strong positive" }
        if impact > 0 { return "Positive" }
        if impact < -0.5 { return "Negative" }
        if impact < 0 { return "Slight negative" }
        return "Neutral"
    }

    private static func average(_ values: [Int]) -> Double? {
        guard !values.isEmpty else { return nil }
        return Double(values.reduce(0, +)) / Double(values.count)
    }

    private static func isCompleted(_ habitId: String, log: DailyLog) -> Bool {
        log.completedHabitIds.contains(habitId)
    }

    private static func isRest(_ date: String, logs: [String: DailyLog]) -> Bool {
        logs[date]?.rest == true
    }

    private static func currentStreak(habitId: String, logs: [String: DailyLog], today: String) -> Int {
        var streak = 0
        var cursor = today
        if let todayLog = logs[today], !todayLog.rest, !isCompleted(habitId, log: todayLog) {
            cursor = DateKeys.addDays(today, -1)
        } else if logs[today]?.rest == true {
            cursor = DateKeys.addDays(today, -1)
        }
        while let log = logs[cursor] {
            if log.rest {
                cursor = DateKeys.addDays(cursor, -1)
                continue
            }
            if !isCompleted(habitId, log: log) { break }
            streak += 1
            cursor = DateKeys.addDays(cursor, -1)
        }
        return streak
    }

    private static func bestStreak(habitId: String, sortedDates: [String], logs: [String: DailyLog]) -> Int {
        var best = 0
        var current = 0
        var previous: String?
        for date in sortedDates {
            if let previous, DateKeys.daysBetween(previous, date) > 1 {
                var gap = DateKeys.addDays(previous, 1)
                var onlyRest = true
                while gap < date {
                    if logs[gap]?.rest != true { onlyRest = false; break }
                    gap = DateKeys.addDays(gap, 1)
                }
                if !onlyRest { current = 0 }
            }
            previous = date
            guard let log = logs[date] else { continue }
            if log.rest { continue }
            if isCompleted(habitId, log: log) {
                current += 1
                best = max(best, current)
            } else {
                current = 0
            }
        }
        return best
    }

    private static func neverMissTwice(habitId: String, logs: [String: DailyLog], today: String) -> Bool {
        var yesterday = DateKeys.addDays(today, -1)
        while isRest(yesterday, logs: logs) {
            yesterday = DateKeys.addDays(yesterday, -1)
        }
        guard let yesterdayLog = logs[yesterday] else { return false }
        if isCompleted(habitId, log: yesterdayLog) { return false }
        if logs[today]?.rest == true { return false }
        guard let todayLog = logs[today] else { return true }
        return !isCompleted(habitId, log: todayLog)
    }

    private static func habitImpacts(habits: [Habit], ratedLogs: [DailyLog]) -> [HabitImpact] {
        habits.map { habit in
            var completedRatings: [Int] = []
            var missedRatings: [Int] = []
            for log in ratedLogs {
                guard let rating = log.rating else { continue }
                if isCompleted(habit.id, log: log) {
                    completedRatings.append(rating)
                } else {
                    missedRatings.append(rating)
                }
            }
            let doneAvg = average(completedRatings)
            let missedAvg = average(missedRatings)
            let enough = !completedRatings.isEmpty && !missedRatings.isEmpty
            let impactFixed: Double? = {
                guard enough, let doneAvg, let missedAvg else { return nil }
                return (doneAvg - missedAvg).rounded(toPlaces: 2)
            }()
            return HabitImpact(
                habitId: habit.id,
                title: habit.title,
                category: habit.category,
                avgRatingWhenCompleted: doneAvg?.rounded(toPlaces: 2),
                avgRatingWhenMissed: missedAvg?.rounded(toPlaces: 2),
                impact: impactFixed,
                completedDays: completedRatings.count,
                missedDays: missedRatings.count,
                hasEnoughData: enough
            )
        }
        .sorted { a, b in
            switch (a.impact, b.impact) {
            case (nil, nil): return false
            case (nil, _): return false
            case (_, nil): return true
            case let (l?, r?): return l > r
            }
        }
    }

    private static func timeBlockImpacts(habits: [Habit], ratedLogs: [DailyLog]) -> [TimeBlockImpact] {
        Categories.order.map { category in
            let blockHabits = habits.filter { $0.category == category }
            if blockHabits.isEmpty {
                return TimeBlockImpact(
                    category: category,
                    label: Categories.labels[category] ?? category.rawValue,
                    avgRating: nil,
                    blockCompleteDays: 0,
                    eligibleDays: 0,
                    habitCount: 0
                )
            }
            var ratings: [Int] = []
            for log in ratedLogs {
                let block = DailyProgress.getBlockProgress(
                    habits: habits,
                    category: category,
                    completedIds: Set(log.completedHabitIds),
                    fullTime: DailyProgress.isLogFullTime(log)
                )
                if block.isComplete, let rating = log.rating {
                    ratings.append(rating)
                }
            }
            return TimeBlockImpact(
                category: category,
                label: Categories.labels[category] ?? category.rawValue,
                avgRating: average(ratings)?.rounded(toPlaces: 2),
                blockCompleteDays: ratings.count,
                eligibleDays: ratedLogs.count,
                habitCount: blockHabits.count
            )
        }
    }

    private static func weeklyRecap(
        habits: [Habit],
        logs: [String: DailyLog],
        impacts: [HabitImpact],
        today: String
    ) -> WeeklyRecap {
        let start = DateKeys.addDays(today, -6)
        var loggedDays = 0
        var restDays = 0
        var perfectDays = 0
        var ratings: [Int] = []
        var blockHits: [(HabitCategory, Int)] = Categories.order.map { ($0, 0) }

        var cursor = start
        while cursor <= today {
            if let log = logs[cursor] {
                if log.rest {
                    restDays += 1
                } else {
                    let mark = DailyProgress.dayMark(habits: habits, log: log)
                    if mark != .empty { loggedDays += 1 }
                    if DailyProgress.isPerfectDay(habits: habits, log: log) { perfectDays += 1 }
                    if let rating = log.rating { ratings.append(rating) }
                    for index in blockHits.indices {
                        let category = blockHits[index].0
                        let block = DailyProgress.getBlockProgress(
                            habits: habits,
                            category: category,
                            completedIds: Set(log.completedHabitIds),
                            fullTime: DailyProgress.isLogFullTime(log)
                        )
                        if block.isComplete {
                            blockHits[index].1 += 1
                        }
                    }
                }
            }
            cursor = DateKeys.addDays(cursor, 1)
        }

        return WeeklyRecap(
            start: start,
            end: today,
            loggedDays: loggedDays,
            restDays: restDays,
            perfectDays: perfectDays,
            averageRating: average(ratings)?.rounded(toPlaces: 1),
            strongestHabit: impacts.first(where: { $0.hasEnoughData })?.title,
            blockHits: blockHits
        )
    }

    private static func highlightEntries(logs: [String: DailyLog]) -> [HighlightEntry] {
        logs.values
            .filter { !$0.highlight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || $0.rest }
            .sorted { $0.date > $1.date }
            .map {
                HighlightEntry(
                    date: $0.date,
                    highlight: $0.highlight.trimmingCharacters(in: .whitespacesAndNewlines),
                    rating: $0.rating,
                    rest: $0.rest
                )
            }
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let p = pow(10.0, Double(places))
        return (self * p).rounded() / p
    }
}
