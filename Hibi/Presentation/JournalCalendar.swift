import Foundation

/// UTC is a neutral coordinate system for laying out civil days.
struct JournalCalendar {
    let calendar: Calendar

    init(locale: Locale) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.timeZone = .gmt
        self.calendar = calendar
    }

    func date(_ day: CalendarDay) -> Date {
        calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day))!
    }

    func monthStart(_ day: CalendarDay) -> Date {
        calendar.date(from: DateComponents(year: day.year, month: day.month, day: 1))!
    }

    func days(in month: Date) -> [CalendarDay?] {
        let weekday = calendar.component(.weekday, from: month)
        let blanks = (weekday - calendar.firstWeekday + 7) % 7
        let components = calendar.dateComponents([.year, .month], from: month)
        return Array(repeating: nil, count: blanks) + calendar.range(of: .day, in: .month, for: month)!.map {
            CalendarDay(year: components.year!, month: components.month!, day: $0)
        }
    }

    func label(_ date: Date, template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = calendar.locale
        formatter.calendar = calendar
        formatter.timeZone = .gmt
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }
}
