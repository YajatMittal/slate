import Foundation

struct Goal: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var isDone = false
}

enum EntryKind: String, Codable {
    case task
    case breakTime = "break"
}

/// One block of time in the day's log: either a task or a break.
struct Entry: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: EntryKind
    var title: String
    var start: Date
    var end: Date?

    var isRunning: Bool { end == nil }

    func duration(at now: Date) -> TimeInterval {
        max(0, (end ?? now).timeIntervalSince(start))
    }
}

/// Everything logged for one calendar day. `id` is the date as yyyy-MM-dd.
struct Day: Codable, Identifiable, Hashable {
    var id: String
    var goals: [Goal] = []
    var entries: [Entry] = []
    var notes: String = ""
    /// A name the user gave the day. nil means use the default ("Today", "Dec 5").
    var title: String?

    var isEmpty: Bool {
        title == nil && goals.isEmpty && entries.isEmpty && notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var runningEntry: Entry? { entries.last(where: \.isRunning) }
    var goalsDone: Int { goals.filter(\.isDone).count }

    func workTime(at now: Date) -> TimeInterval {
        entries.filter { $0.kind == .task }.reduce(0) { $0 + $1.duration(at: now) }
    }

    func breakTime(at now: Date) -> TimeInterval {
        entries.filter { $0.kind == .breakTime }.reduce(0) { $0 + $1.duration(at: now) }
    }

    var date: Date { DayKey.date(from: id) ?? .now }
}

enum DayKey {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(for date: Date) -> String { formatter.string(from: date) }
    static func date(from key: String) -> Date? { formatter.date(from: key) }
    static var today: String { key(for: .now) }
}
