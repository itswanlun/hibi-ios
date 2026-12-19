import Foundation
import SwiftData

@Model
final class StoredEntry {
    @Attribute(.unique) var dayKey: String
    var statusValue: String

    init(_ entry: DailyEntry) {
        dayKey = entry.date.key
        statusValue = entry.status.rawValue
    }
}

@MainActor
final class LocalEntryRepository: EntryRepository {
    private let context: ModelContext

    init(configuration: ModelConfiguration = ModelConfiguration(cloudKitDatabase: .none)) throws {
        let container = try ModelContainer(for: StoredEntry.self, StoredMoodEntry.self, configurations: configuration)
        context = ModelContext(container)
        context.autosaveEnabled = false
    }

    func entries() throws -> [DailyEntry] {
        let request = FetchDescriptor<StoredEntry>(sortBy: [SortDescriptor(\.dayKey)])
        return try context.fetch(request).map { record in
            guard let day = CalendarDay(key: record.dayKey),
                  let status = DailyStatus(rawValue: record.statusValue) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return DailyEntry(date: day, status: status)
        }
    }

    private func record(on date: CalendarDay) throws -> StoredEntry? {
        let key = date.key
        var request = FetchDescriptor<StoredEntry>(predicate: #Predicate { $0.dayKey == key })
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    func save(_ entry: DailyEntry) throws {
        if let existing = try record(on: entry.date) {
            existing.statusValue = entry.status.rawValue
        } else {
            context.insert(StoredEntry(entry))
        }
        try persist()
    }

    func remove(on date: CalendarDay) throws {
        guard let existing = try record(on: date) else { return }
        context.delete(existing)
        try persist()
    }

    func remove(before cutoff: CalendarDay) throws {
        let key = cutoff.key
        let request = FetchDescriptor<StoredEntry>(predicate: #Predicate { $0.dayKey < key })
        for record in try context.fetch(request) { context.delete(record) }
        let moods = FetchDescriptor<StoredMoodEntry>(predicate: #Predicate { $0.dayKey < key })
        for record in try context.fetch(moods) { context.delete(record) }
        try persist()
    }

    func clear() throws {
        for record in try context.fetch(FetchDescriptor<StoredEntry>()) {
            context.delete(record)
        }
        for record in try context.fetch(FetchDescriptor<StoredMoodEntry>()) { context.delete(record) }
        try persist()
    }

    func moodEntries() throws -> [MoodEntry] {
        try context.fetch(FetchDescriptor<StoredMoodEntry>(sortBy: [SortDescriptor(\.dayKey)])).map { record in
            guard let day = CalendarDay(key: record.dayKey), let mood = Mood(rawValue: record.moodValue) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return MoodEntry(date: day, mood: mood, note: record.note)
        }
    }

    private func moodRecord(on date: CalendarDay) throws -> StoredMoodEntry? {
        let key = date.key
        var request = FetchDescriptor<StoredMoodEntry>(predicate: #Predicate { $0.dayKey == key })
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    func saveMood(_ entry: MoodEntry) throws {
        if let record = try moodRecord(on: entry.date) {
            record.moodValue = entry.mood.rawValue
            record.note = entry.note
        } else { context.insert(StoredMoodEntry(entry)) }
        try persist()
    }

    func removeMood(on date: CalendarDay) throws {
        guard let record = try moodRecord(on: date) else { return }
        context.delete(record)
        try persist()
    }

    private func persist() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

@Model
final class StoredMoodEntry {
    @Attribute(.unique) var dayKey: String
    var moodValue: String
    var note: String

    init(_ entry: MoodEntry) {
        dayKey = entry.date.key
        moodValue = entry.mood.rawValue
        note = entry.note
    }
}
