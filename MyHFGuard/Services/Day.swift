import Foundation

/// A calendar date without a time (yyyy-MM-dd), always in the Gregorian calendar.
/// Using plain numbers avoids a date moving by one day between time zones.
struct Day: Equatable, Comparable, Hashable {
    let year: Int, month: Int, day: Int

    static let malaysia: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kuala_Lumpur")!
        return calendar
    }()

    /// Nil when the date does not exist, e.g. 30 February.
    init?(year: Int, month: Int, day: Int) {
        let parts = DateComponents(calendar: Self.malaysia, timeZone: Self.malaysia.timeZone, year: year, month: month, day: day)
        guard parts.isValidDate else { return nil }
        self.year = year; self.month = month; self.day = day
    }

    /// Reads "yyyy-MM-dd"; anything after the first 10 characters is ignored.
    init?(_ iso: String) {
        let parts = iso.prefix(10).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    init(_ date: Date) {
        let parts = Self.malaysia.dateComponents([.year, .month, .day], from: date)
        year = parts.year!; month = parts.month!; day = parts.day!
    }

    static var today: Day { Day(Date()) }

    /// Noon in Malaysia, for the date picker.
    var date: Date {
        Self.malaysia.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    var iso: String { String(format: "%04d-%02d-%02d", year, month, day) }

    /// Whole years from this birth date to `today`.
    func age(on today: Day = .today) -> Int {
        let hadBirthday = (today.month, today.day) >= (month, day)
        return today.year - year - (hadBirthday ? 0 : 1)
    }

    func formatted(in language: AppLanguage) -> String {
        date.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: language.locale, calendar: Self.malaysia, timeZone: Self.malaysia.timeZone))
    }

    static func < (a: Day, b: Day) -> Bool { (a.year, a.month, a.day) < (b.year, b.month, b.day) }
}
