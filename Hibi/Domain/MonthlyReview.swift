import Foundation

enum Retention: Int, CaseIterable {
    case forever = 0, twelve = 12, six = 6, three = 3

    func cutoff(on today: CalendarDay) -> CalendarDay? {
        guard self != .forever else { return nil }
        let index = max(0, (today.year - 1) * 12 + today.month - rawValue)
        return CalendarDay(year: index / 12 + 1, month: index % 12 + 1, day: 1)
    }
}

private extension CalendarDay {
    // Proleptic Gregorian day number. Adjacent civil days differ by one.
    var ordinal: Int {
        let y = year - (month <= 2 ? 1 : 0)
        let m = month + (month <= 2 ? 9 : -3)
        return 365 * y + y / 4 - y / 100 + y / 400 + (153 * m + 2) / 5 + day
    }
}

struct MonthlyReview {
    let flow: Int
    let pause: Int
    let unrecorded: Int
    let lastFlow: CalendarDay?
    let elapsedDays: Int?
    let meanInterval: Double?

    init(month: CalendarDay, today: CalendarDay, records: [CalendarDay: DailyStatus]) {
        let start = CalendarDay(year: month.year, month: month.month, day: 1)!
        let end = (28...31).reversed().compactMap { CalendarDay(year: month.year, month: month.month, day: $0) }.first!
        let through = min(end, today)
        var flowers = 0, stars = 0
        var last: CalendarDay?
        var previous: CalendarDay?
        var intervalStart: CalendarDay?
        var intervals = [Int]()
        for day in records.keys.sorted() where day <= through {
            if previous.map({ day.ordinal - $0.ordinal }) != 1 { intervalStart = nil }
            if records[day] == .occurred {
                last = day
                if day >= start {
                    flowers += 1
                    if let intervalStart { intervals.append(day.ordinal - intervalStart.ordinal) }
                }
                intervalStart = day
            } else if day >= start { stars += 1 }
            previous = day
        }
        flow = flowers
        pause = stars
        unrecorded = max(0, through.ordinal - start.ordinal + 1) - flowers - stars
        lastFlow = last
        elapsedDays = last.map { through.ordinal - $0.ordinal }
        meanInterval = intervals.count >= 2 ? Double(intervals.reduce(0, +)) / Double(intervals.count) : nil
    }
}
