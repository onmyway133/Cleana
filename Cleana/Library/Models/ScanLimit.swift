import Foundation

/// How many scans an unlicensed Mac gets per calendar day.
nonisolated struct ScanLimit: Equatable, Sendable {
    static let perDay = 5

    /// Start of the day `count` belongs to.
    var day: Date
    var count: Int

    /// Scans left on the day containing `date`. A new day starts over.
    func remaining(at date: Date, calendar: Calendar = .current) -> Int {
        guard calendar.isDate(day, inSameDayAs: date) else { return Self.perDay }
        return max(0, Self.perDay - count)
    }

    /// Counts one scan on the day containing `date`.
    func recording(at date: Date, calendar: Calendar = .current) -> ScanLimit {
        guard calendar.isDate(day, inSameDayAs: date) else {
            return ScanLimit(day: calendar.startOfDay(for: date), count: 1)
        }
        return ScanLimit(day: day, count: count + 1)
    }
}
