enum DailyStatus: String, Codable {
    case occurred
    case didNotOccur
}

enum JournalMode: String {
    case body, mood
}

enum Mood: String, Codable, CaseIterable {
    case happy, calm, low, anxious, angry
}

struct MoodEntry: Identifiable, Equatable {
    let date: CalendarDay
    let mood: Mood
    let note: String
    var id: CalendarDay { date }
}

struct DailyEntry: Identifiable, Equatable {
    let date: CalendarDay
    let status: DailyStatus
    var id: CalendarDay { date }
}

@MainActor
protocol EntryRepository {
    func entries() throws -> [DailyEntry]
    func save(_ entry: DailyEntry) throws
    func remove(on date: CalendarDay) throws
    func remove(before cutoff: CalendarDay) throws
    func clear() throws
    func moodEntries() throws -> [MoodEntry]
    func saveMood(_ entry: MoodEntry) throws
    func removeMood(on date: CalendarDay) throws
}
