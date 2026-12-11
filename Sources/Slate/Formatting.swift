import Foundation

enum Fmt {
    /// "2h 05m", "14m"
    static func duration(_ t: TimeInterval) -> String {
        let minutes = Int(t) / 60
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? String(format: "%dh %02dm", h, m) : "\(m)m"
    }

    /// "1:02:03" or "02:03", for live timers
    static func clock(_ t: TimeInterval) -> String {
        let s = Int(t)
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }

    static func time(_ d: Date) -> String {
        d.formatted(date: .omitted, time: .shortened)
    }

    /// The day's name: its custom title, or Today / Yesterday / "Dec 5".
    static func name(_ day: Day) -> String {
        if let title = day.title, !title.isEmpty { return title }
        return defaultName(day)
    }

    static func defaultName(_ day: Day) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day.date) { return "Today" }
        if cal.isDateInYesterday(day.date) { return "Yesterday" }
        return day.date.formatted(.dateTime.month(.abbreviated).day())
    }

    static func longDate(_ day: Day) -> String {
        day.date.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }
}
