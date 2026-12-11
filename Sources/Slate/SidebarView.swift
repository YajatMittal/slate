import SwiftUI

struct SidebarView: View {
    @Environment(Store.self) private var store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            List {
                ForEach(sections(), id: \.title) { section in
                    Section {
                        ForEach(Array(section.days.enumerated()), id: \.element.id) { index, day in
                            row(day, now: context.date, showDivider: index < section.days.count - 1)
                                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                                .listRowSeparator(.hidden)
                        }
                    } header: {
                        if section.title == "Today" {
                            appHeader
                        } else {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(section.title)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .padding(.leading, 2)
                                Rectangle().fill(Theme.hairline).frame(height: 1)
                                    .padding(.trailing, 10)
                            }
                            .padding(.top, 10)
                            .padding(.bottom, 6)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            // Breathing room between the window buttons and the first day.
            .safeAreaPadding(.top, 10)
        }
    }

    /// Title block at the top of the sidebar, like the folder name in Notes.
    private var appHeader: some View {
        let logged = store.sidebarDays.filter { !$0.isEmpty }.count
        return VStack(alignment: .leading, spacing: 2) {
            Text("Slate")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(.primary)
            Text(logged == 1 ? "1 day logged" : "\(logged) days logged")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
            Rectangle().fill(Theme.hairline).frame(height: 1)
                .padding(.trailing, 10)
                .padding(.top, 10)
        }
        .padding(.leading, 2)
        .padding(.top, 2)
        .padding(.bottom, 6)
    }

    private func row(_ day: Day, now: Date, showDivider: Bool) -> some View {
        let selected = store.selectedDayID == day.id
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(Fmt.name(day))
                    .lineLimit(1)
                    .font(.system(size: 14, weight: .semibold))
                if day.runningEntry != nil {
                    Circle().fill(Theme.accent).frame(width: 6, height: 6)
                }
            }
            HStack(spacing: 6) {
                Text(day.date.formatted(.dateTime.weekday(.wide)))
                    .foregroundStyle(.primary.opacity(0.8))
                Text(summary(day, now: now))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .font(.system(size: 12.5))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.accent.opacity(0.28))
            }
        }
        .overlay(alignment: .bottom) {
            if showDivider && !selected {
                Rectangle().fill(Theme.hairline).frame(height: 1).padding(.horizontal, 12)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { store.selectedDayID = day.id }
    }

    private func summary(_ day: Day, now: Date) -> String {
        var parts: [String] = []
        let worked = day.workTime(at: now)
        if worked >= 60 { parts.append(Fmt.duration(worked)) }
        if !day.goals.isEmpty { parts.append("\(day.goalsDone)/\(day.goals.count) goals") }
        return parts.isEmpty ? "No entries" : parts.joined(separator: " · ")
    }

    private struct DaySection { let title: String; let days: [Day] }

    private func sections() -> [DaySection] {
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: .now)
        var today: [Day] = [], week: [Day] = [], earlier: [Day] = []
        for day in store.sidebarDays {
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: day.date), to: startOfToday).day ?? 0
            if days <= 0 { today.append(day) } else if days <= 7 { week.append(day) } else { earlier.append(day) }
        }
        return [DaySection(title: "Today", days: today),
                DaySection(title: "Previous 7 Days", days: week),
                DaySection(title: "Earlier", days: earlier)].filter { !$0.days.isEmpty }
    }
}
