import Foundation
import AppKit
import Observation

/// Holds all days and saves them as a JSON file in Application Support.
@MainActor
@Observable
final class Store {
    private(set) var days: [String: Day] = [:]
    var selectedDayID: String? = DayKey.today

    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private let fileURL: URL

    #if DEBUG
    /// Lets the debug demo script reach the store.
    static weak var current: Store?
    #endif

    init() {
        #if DEBUG
        defer { Store.current = self }
        #endif
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let folder = support.appendingPathComponent("Slate", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let custom = ProcessInfo.processInfo.environment["SLATE_DATA"] {
            fileURL = URL(fileURLWithPath: custom)
        } else {
            fileURL = folder.appendingPathComponent("slate.json")
        }
        load()

        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.saveNow() }
        }
    }

    /// Days shown in the sidebar: today plus any day with something in it, newest first.
    var sidebarDays: [Day] {
        var all = days.values.filter { !$0.isEmpty }
        if !all.contains(where: { $0.id == DayKey.today }) {
            all.append(Day(id: DayKey.today))
        }
        return all.sorted { $0.id > $1.id }
    }

    func day(_ id: String) -> Day { days[id] ?? Day(id: id) }

    func update(_ id: String, _ change: (inout Day) -> Void) {
        var day = day(id)
        change(&day)
        days[id] = day
        scheduleSave()
    }

    // MARK: Time tracking

    /// Whatever is being timed right now, on any day. A task or break that
    /// runs past midnight stays on the day it started.
    var running: (dayID: String, entry: Entry)? {
        for day in days.values.sorted(by: { $0.id > $1.id }) {
            if let entry = day.runningEntry { return (day.id, entry) }
        }
        return nil
    }

    /// Starts a task, closing whatever was running on any day.
    func startTask(_ title: String, in id: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        stopAll()
        update(id) { $0.entries.append(Entry(kind: .task, title: title, start: .now)) }
    }

    func startBreak(in id: String) {
        stopAll()
        update(id) { $0.entries.append(Entry(kind: .breakTime, title: "Break", start: .now)) }
    }

    /// Ends whatever is running, wherever it is.
    func stopAll() {
        let now = Date.now
        for id in days.keys where days[id]?.runningEntry != nil {
            update(id) { day in
                for i in day.entries.indices where day.entries[i].end == nil {
                    day.entries[i].end = now
                }
            }
        }
    }

    /// The last task before the current break, so it can be picked back up.
    func taskToResume() -> Entry? {
        guard let running, running.entry.kind == .breakTime else { return nil }
        return days.values.sorted { $0.id > $1.id }
            .lazy.compactMap { $0.entries.last(where: { $0.kind == .task }) }.first
    }

    // MARK: Saving

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let list = try? decoder.decode([Day].self, from: data) {
            days = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let list = days.values.filter { !$0.isEmpty }.sorted { $0.id < $1.id }
        guard let data = try? encoder.encode(list) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
