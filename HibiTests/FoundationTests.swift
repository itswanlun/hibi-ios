import XCTest
import SwiftData
@testable import Hibi

final class FoundationTests: XCTestCase {
    @MainActor
    func testMoodAndBodyRemainIndependentAndSurviveReopening() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("mood.store")
        func open() throws -> LocalEntryRepository {
            try LocalEntryRepository(configuration: ModelConfiguration(url: url, cloudKitDatabase: .none))
        }
        let day = try XCTUnwrap(CalendarDay(key: "2026-12-19"))
        let body = DailyEntry(date: day, status: .occurred)
        let mood = MoodEntry(date: day, mood: .calm, note: "今天慢慢來。\nA quiet day.")
        do {
            let store = try open()
            try store.save(body)
            try store.saveMood(MoodEntry(date: day, mood: .low, note: ""))
            try store.saveMood(mood)
        }
        do {
            let store = try open()
            XCTAssertEqual(try store.entries(), [body])
            XCTAssertEqual(try store.moodEntries(), [mood])
            try store.remove(on: day)
            XCTAssertEqual(try store.moodEntries(), [mood])
            try store.save(body)
            try store.removeMood(on: day)
            XCTAssertEqual(try store.entries(), [body])
            XCTAssertTrue(try store.moodEntries().isEmpty)
            try store.saveMood(mood)
            try store.clear()
        }
        XCTAssertTrue(try open().entries().isEmpty)
        XCTAssertTrue(try open().moodEntries().isEmpty)
    }

    @MainActor
    func testExistingBodyStoreMigratesWithoutLosingEntries() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("legacy.store")
        let day = try XCTUnwrap(CalendarDay(key: "2026-12-19"))
        let entry = DailyEntry(date: day, status: .didNotOccur)
        do {
            let container = try ModelContainer(for: StoredEntry.self, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
            let context = ModelContext(container)
            context.insert(StoredEntry(entry))
            try context.save()
        }
        let store = try LocalEntryRepository(configuration: ModelConfiguration(url: url, cloudKitDatabase: .none))
        XCTAssertEqual(try store.entries(), [entry])
        XCTAssertTrue(try store.moodEntries().isEmpty)
        try store.saveMood(MoodEntry(date: day, mood: .happy, note: ""))
        XCTAssertEqual(try store.entries(), [entry])
    }

    @MainActor
    func testMoodRetentionPreservesBoundary() throws {
        let cutoff = try XCTUnwrap(CalendarDay(key: "2026-10-01"))
        let older = try XCTUnwrap(CalendarDay(key: "2026-09-30"))
        let store = try LocalEntryRepository(configuration: ModelConfiguration(isStoredInMemoryOnly: true))
        let kept = MoodEntry(date: cutoff, mood: .anxious, note: "Keep this note")
        try store.saveMood(MoodEntry(date: older, mood: .angry, note: "Remove this note"))
        try store.saveMood(kept)
        try store.remove(before: cutoff)
        XCTAssertEqual(try store.moodEntries(), [kept])
    }

    func testLeapYearsAndCanonicalKeys() {
        XCTAssertEqual(CalendarDay(key: "2000-02-29")?.key, "2000-02-29")
        for invalid in ["1900-02-29", "2023-02-29", "2024-04-31", "2024-2-01", "0000-01-01"] {
            XCTAssertNil(CalendarDay(key: invalid))
        }
    }

    func testLocalDayAtYearBoundary() throws {
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: "2000-01-01T02:00:00Z"))
        let east = try XCTUnwrap(CalendarDay(instant: instant, timeZone: XCTUnwrap(TimeZone(identifier: "Asia/Taipei"))))
        let west = try XCTUnwrap(CalendarDay(instant: instant, timeZone: XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))))
        XCTAssertEqual(east.key, "2000-01-01")
        XCTAssertEqual(west.key, "1999-12-31")
        XCTAssertLessThan(west, east)
        XCTAssertEqual(CalendarDay(key: east.key), east)
    }

    @MainActor
    func testChangesSurviveReopeningStore() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func open() throws -> LocalEntryRepository {
            try LocalEntryRepository(configuration: ModelConfiguration(url: folder.appendingPathComponent("test.store"), cloudKitDatabase: .none))
        }
        let first = try XCTUnwrap(CalendarDay(key: "2000-02-29"))
        let second = try XCTUnwrap(CalendarDay(key: "2000-03-01"))
        let pause = DailyEntry(date: first, status: .didNotOccur)
        let flow = DailyEntry(date: second, status: .occurred)
        do {
            let store = try open()
            XCTAssertEqual(try store.entries(), [])
            try store.save(flow)
            try store.save(DailyEntry(date: first, status: .occurred))
            try store.save(pause)
        }
        do {
            let store = try open()
            XCTAssertEqual(try store.entries(), [pause, flow])
            try store.remove(on: first)
            try store.remove(on: first)
        }
        do {
            let store = try open()
            XCTAssertEqual(try store.entries(), [flow])
            try store.clear()
        }
        XCTAssertEqual(try open().entries(), [])
    }
}

extension FoundationTests {
    func testLeapMonthGridUsesRegionalFirstWeekday() throws {
        let first = try XCTUnwrap(CalendarDay(key: "2024-02-01"))
        for (locale, leading) in [("en_US", 4), ("en_GB", 3)] {
            let journal = JournalCalendar(locale: Locale(identifier: locale))
            let cells = journal.days(in: journal.monthStart(first))
            XCTAssertEqual(cells.prefix(while: { $0 == nil }).count, leading)
            XCTAssertEqual(cells.compactMap { $0 }.map(\.day), Array(1...29))
        }
    }
}

extension FoundationTests {
    func testReviewCountsMissingDaysAndCompleteIntervalsAcrossMonths() throws {
        let days = try ["2024-02-29", "2024-03-01", "2024-03-02", "2024-03-03", "2024-03-05", "2024-03-06", "2024-03-07"].map {
            try XCTUnwrap(CalendarDay(key: $0))
        }
        var records = Dictionary(uniqueKeysWithValues: days.map { ($0, DailyStatus.occurred) })
        records[days[1]] = .didNotOccur
        let review = MonthlyReview(month: days[1], today: days[4], records: records)
        XCTAssertEqual(review.flow, 3)
        XCTAssertEqual(review.pause, 1)
        XCTAssertEqual(review.unrecorded, 1)
        XCTAssertEqual(review.lastFlow, days[4])
        XCTAssertEqual(review.elapsedDays, 0)
        XCTAssertEqual(review.meanInterval, 1.5)
        records.removeValue(forKey: days[1])
        XCTAssertNil(MonthlyReview(month: days[1], today: days[4], records: records).meanInterval)
        let incomplete = MonthlyReview(month: days[1], today: days[4], records: [days[0]: .occurred])
        XCTAssertEqual(incomplete.elapsedDays, 5)
        XCTAssertEqual(incomplete.unrecorded, 5)
    }

    @MainActor
    func testRetentionPreservesBoundaryAndClearsOlderRecords() throws {
        let today = try XCTUnwrap(CalendarDay(key: "2025-01-15"))
        let cutoff = try XCTUnwrap(Retention.three.cutoff(on: today))
        XCTAssertEqual(cutoff.key, "2024-11-01")
        XCTAssertEqual(Retention.six.cutoff(on: today)?.key, "2024-08-01")
        XCTAssertEqual(Retention.twelve.cutoff(on: today)?.key, "2024-02-01")
        XCTAssertNil(Retention.forever.cutoff(on: today))
        let older = try XCTUnwrap(CalendarDay(key: "2024-10-31"))
        let store = try LocalEntryRepository(configuration: ModelConfiguration(isStoredInMemoryOnly: true))
        let kept = DailyEntry(date: cutoff, status: .didNotOccur)
        try store.save(DailyEntry(date: older, status: .occurred))
        try store.save(kept)
        try store.remove(before: cutoff)
        XCTAssertEqual(try store.entries(), [kept])
        try store.clear()
        XCTAssertTrue(try store.entries().isEmpty)
    }
}
