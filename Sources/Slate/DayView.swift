import SwiftUI

struct DayView: View {
    let dayID: String
    @Environment(Store.self) private var store

    @State private var newGoal = ""
    @State private var newTask = ""
    @State private var editing: Entry?
    @State private var titleDraft = ""
    @FocusState private var titleFocused: Bool

    private var day: Day { store.day(dayID) }
    private var isToday: Bool { dayID == DayKey.today }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(alignment: .leading, spacing: 30) {
                        progress(now: context.date)
                        if isToday { nowBar(now: context.date) }
                    }
                }
                goals
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    log(now: context.date)
                }
                notes
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, 48)
            .padding(.top, 8)
            .padding(.bottom, 48)
            .frame(maxWidth: .infinity)
        }
        .sheet(item: $editing) { entry in
            EntryEditor(entry: entry) { updated in
                store.update(dayID) { day in
                    if let i = day.entries.firstIndex(where: { $0.id == updated.id }) {
                        day.entries[i] = updated
                        day.entries.sort { $0.start < $1.start }
                    }
                }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(day.date.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            // Vertical axis lets the field grow to the big font instead of clipping it.
            TextField(Fmt.defaultName(day), text: $titleDraft, axis: .vertical)
                .lineLimit(1...2)
                .textFieldStyle(.plain)
                .font(.system(size: 30, weight: .bold))
                .focused($titleFocused)
                .onSubmit { titleFocused = false }
                .onChange(of: titleFocused) { _, focused in if !focused { saveTitle() } }
                .onAppear { titleDraft = Fmt.name(day) }
        }
    }

    /// Clearing the title, or typing the default back, returns to the default name.
    private func saveTitle() {
        let trimmed = titleDraft.trimmingCharacters(in: .whitespaces)
        let custom: String? = (trimmed.isEmpty || trimmed == Fmt.defaultName(day)) ? nil : trimmed
        if custom != day.title { store.update(dayID) { $0.title = custom } }
        titleDraft = Fmt.name(day)
    }

    // MARK: Progress

    private func progress(now: Date) -> some View {
        let total = day.goals.count
        let done = day.goalsDone
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                stat("Worked", Fmt.duration(day.workTime(at: now)))
                divider
                stat("Breaks", Fmt.duration(day.breakTime(at: now)))
                divider
                stat("Goals", total == 0 ? "–" : "\(done) of \(total)")
            }
            if total > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.hairline)
                        Capsule().fill(Theme.accent)
                            .frame(width: geo.size.width * CGFloat(done) / CGFloat(total))
                    }
                }
                .frame(height: 5)
                .animation(.easeOut(duration: 0.25), value: done)
            }
        }
        .padding(18)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 34)
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit())
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Now bar

    @ViewBuilder
    private func nowBar(now: Date) -> some View {
        HStack(spacing: 12) {
            if let running = store.running?.entry {
                Image(systemName: running.kind == .task ? "circle.fill" : "cup.and.saucer.fill")
                    .font(.system(size: running.kind == .task ? 8 : 13))
                    .foregroundStyle(running.kind == .task ? Theme.accent : .secondary)
                    .frame(width: 16)
                Text(running.kind == .task ? running.title : "On a break")
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                Text(Fmt.clock(running.duration(at: now)))
                    .font(.system(size: 14, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                if running.kind == .task {
                    Button { store.startBreak(in: dayID) } label: {
                        Label("Take a Break", systemImage: "cup.and.saucer.fill")
                    }
                    .buttonStyle(PillButtonStyle())
                    Button { store.stopAll() } label: {
                        Label("Done", systemImage: "checkmark")
                    }
                    .buttonStyle(PillButtonStyle(prominent: true))
                    .keyboardShortcut(.return, modifiers: [.command])
                } else {
                    if let resume = store.taskToResume() {
                        Button { store.startTask(resume.title, in: dayID) } label: {
                            Label("Back to \(resume.title)", systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(PillButtonStyle())
                        .frame(maxWidth: 220, alignment: .trailing)
                    }
                    Button { store.stopAll() } label: {
                        Label("End Break", systemImage: "stop.fill")
                    }
                    .buttonStyle(PillButtonStyle(prominent: true))
                }
            } else {
                Image(systemName: "play.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .frame(width: 16)
                TextField("What are you starting?", text: $newTask)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .onSubmit(start)
                Button { store.startBreak(in: dayID) } label: {
                    Label("Break", systemImage: "cup.and.saucer.fill")
                }
                .buttonStyle(PillButtonStyle())
                Button(action: start) {
                    Label("Start", systemImage: "play.fill")
                }
                .buttonStyle(PillButtonStyle(prominent: true))
                .disabled(newTask.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .controlSize(.regular)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func start() {
        store.startTask(newTask, in: dayID)
        newTask = ""
    }

    // MARK: Goals

    private var goals: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionTitle("Goals")
            ForEach(day.goals) { goal in
                GoalRow(goal: goal, dayID: dayID)
            }
            HStack(spacing: 10) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: 20)
                TextField("Add a goal", text: $newGoal)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .onSubmit {
                        let title = newGoal.trimmingCharacters(in: .whitespaces)
                        guard !title.isEmpty else { return }
                        store.update(dayID) { $0.goals.append(Goal(title: title)) }
                        newGoal = ""
                    }
            }
            .padding(.vertical, 5)
        }
    }

    // MARK: Log

    @ViewBuilder
    private func log(now: Date) -> some View {
        if !day.entries.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                sectionTitle("Log").padding(.bottom, 2)
                LogTimeline(entries: day.entries, now: now,
                            onEdit: { editing = $0 },
                            onDelete: { entry in
                                store.update(dayID) { $0.entries.removeAll { $0.id == entry.id } }
                            })
            }
        }
    }

    // MARK: Notes

    private var notes: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Notes")
            NotesEditor(text: Binding(
                get: { day.notes },
                set: { value in store.update(dayID) { $0.notes = value } }
            ))
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17, weight: .bold))
            .padding(.bottom, 4)
    }
}

/// A goal you can tick, rename in place, or delete.
struct GoalRow: View {
    let goal: Goal
    let dayID: String
    @Environment(Store.self) private var store
    @State private var title = ""
    @State private var hovering = false
    @State private var editingTitle = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Button {
                change { $0.isDone.toggle() }
            } label: {
                Image(systemName: goal.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(goal.isDone ? Theme.accent : Color.secondary.opacity(0.6))
                    .frame(width: 20)
            }
            .buttonStyle(.plain)

            if editingTitle {
                TextField("Goal", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($focused)
                    .onSubmit { focused = false }
                    .onChange(of: focused) { _, isFocused in
                        if !isFocused { commit(); editingTitle = false }
                    }
                    .onAppear { focused = true }
            } else {
                Text(goal.title)
                    .font(.system(size: 14))
                    .strikethrough(goal.isDone, color: .secondary)
                    .foregroundStyle(goal.isDone ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: beginEditing)
                    .help("Click to edit")
            }

            if hovering && !editingTitle {
                Button {
                    store.update(dayID) { $0.goals.removeAll { $0.id == goal.id } }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Delete goal")
            }
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .contextMenu {
            Button("Edit") { beginEditing() }
            Button(goal.isDone ? "Mark as Not Done" : "Mark as Done") { change { $0.isDone.toggle() } }
            Divider()
            Button("Delete", role: .destructive) {
                store.update(dayID) { $0.goals.removeAll { $0.id == goal.id } }
            }
        }
    }

    private func beginEditing() {
        title = goal.title
        editingTitle = true
    }

    /// Saves the edited name. Clearing the name deletes the goal.
    private func commit() {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            store.update(dayID) { $0.goals.removeAll { $0.id == goal.id } }
        } else if trimmed != goal.title {
            change { $0.title = trimmed }
        }
    }

    private func change(_ edit: (inout Goal) -> Void) {
        store.update(dayID) { day in
            if let i = day.goals.firstIndex(where: { $0.id == goal.id }) { edit(&day.goals[i]) }
        }
    }
}

/// Small sheet for fixing a log entry's name or times.
struct EntryEditor: View {
    @State var entry: Entry
    var onSave: (Entry) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            if entry.kind == .task {
                TextField("Task", text: $entry.title)
            }
            DatePicker("Start", selection: $entry.start, displayedComponents: .hourAndMinute)
            if let end = entry.end {
                DatePicker("End", selection: Binding(get: { end }, set: { entry.end = $0 }),
                           in: entry.start..., displayedComponents: .hourAndMinute)
            }
        }
        .formStyle(.grouped)
        .frame(width: 320)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { onSave(entry); dismiss() }
            }
        }
    }
}

/// A plain multi-line editor that grows with its text, so the page scrolls
/// instead of the notes box. Return adds a new line.
struct NotesEditor: View {
    @Binding var text: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Invisible copy of the text that sizes the editor.
            Text(text.isEmpty ? " " : text + "\n")
                .font(.system(size: 14))
                .lineSpacing(3)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .hidden()
            TextEditor(text: $text)
                .font(.system(size: 14))
                // Same off-white label color Notes uses for its body text.
                .foregroundStyle(Color(nsColor: .labelColor))
                .tint(Theme.accent)
                .lineSpacing(3)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
            if text.isEmpty {
                Text("Write anything…")
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
                    .padding(.leading, 5)
                    .allowsHitTesting(false)
            }
        }
        .frame(minHeight: 120, alignment: .topLeading)
        .padding(.leading, -5) // line the text up with the "Notes" heading
    }
}

/// The day's log: one row per entry with the time range, what it was, and
/// how long it took. Rows get a soft highlight on hover.
struct LogTimeline: View {
    let entries: [Entry]
    let now: Date
    var onEdit: (Entry) -> Void
    var onDelete: (Entry) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                LogRow(entry: entry, now: now, showDivider: index < entries.count - 1,
                       onEdit: onEdit, onDelete: onDelete)
            }
        }
        .padding(.horizontal, -10) // rows pad themselves so the hover fill has room
    }
}

private struct LogRow: View {
    let entry: Entry
    let now: Date
    let showDivider: Bool
    var onEdit: (Entry) -> Void
    var onDelete: (Entry) -> Void
    @State private var hovering = false

    private var isBreak: Bool { entry.kind == .breakTime }

    var body: some View {
        HStack(spacing: 14) {
            timeRange
                .font(.system(size: 13).monospacedDigit())
                .frame(width: 150, alignment: .leading)

            if isBreak {
                Label("Break", systemImage: "cup.and.saucer")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            } else {
                Text(entry.title)
                    .font(.system(size: 14, weight: entry.isRunning ? .medium : .regular))
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            Text(Fmt.duration(entry.duration(at: now)))
                .font(.system(size: 13, design: .rounded).monospacedDigit())
                .foregroundStyle(entry.isRunning ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(hovering ? 0.05 : 0))
        )
        .overlay(alignment: .bottom) {
            if showDivider {
                Rectangle().fill(Color.primary.opacity(0.07)).frame(height: 1)
                    .padding(.horizontal, 10)
                    .opacity(hovering ? 0 : 1)
            }
        }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { onEdit(entry) }
        .contextMenu {
            Button("Edit…") { onEdit(entry) }
            Button("Delete", role: .destructive) { onDelete(entry) }
        }
    }

    private var timeRange: Text {
        let start = Text(Fmt.time(entry.start)).foregroundStyle(.secondary)
        let dash = Text("  –  ").foregroundStyle(.tertiary)
        if let end = entry.end {
            return start + dash + Text(Fmt.time(end)).foregroundStyle(.secondary)
        }
        return start + dash + Text("now").foregroundStyle(Theme.accent)
    }
}
