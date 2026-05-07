import SwiftUI
import SwiftData
import UserNotifications

/// Editor for `NotificationSchedule` rows. List + per-schedule detail; mirrors `LocationsEditor`
/// shape.
///
/// This screen exists as a deliberate spec override — see `NotificationSchedule.swift`. The UI
/// nudges declarative phrasing to defend the spec's anti-engagement posture but doesn't enforce.
struct NotificationsEditor: View {
    var body: some View {
        NotificationsEditorContent()
            .navigationTitle("Notifications")
            .toolbar { EditButton() }
    }
}

private struct NotificationsEditorContent: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \NotificationSchedule.sortOrder) private var schedules: [NotificationSchedule]
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]

    @State private var addingSchedule = false
    @State private var pendingDeleteOffsets: IndexSet?
    @State private var authStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        List {
            Section {
                Text("Schedules fire as silent banners at the times you pick. No sound, no badges. Tap a banner to open today's list.")
                    .foregroundStyle(.secondary)
                    .font(.footnote)
            }

            if authStatus == .denied {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notifications are off in iOS Settings.")
                            .font(.subheadline.weight(.semibold))
                        Text("Enable them in Settings → EightyTwenty → Notifications.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 4)
                }
            } else if authStatus == .authorized && !schedules.isEmpty {
                Section {
                    Label("Notifications enabled", systemImage: "checkmark.circle")
                        .foregroundStyle(.green)
                        .font(.footnote)
                }
            }

            Section("Schedules") {
                if schedules.isEmpty {
                    Text("None yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(schedules) { s in
                    NavigationLink {
                        NotificationScheduleDetail(schedule: s)
                    } label: {
                        ScheduleRow(schedule: s)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) { }
                }
                .onDelete { offsets in pendingDeleteOffsets = offsets }
            }

            Section {
                Button {
                    addingSchedule = true
                } label: {
                    Label("Add schedule", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $addingSchedule) {
            AddScheduleSheet()
        }
        .alert("Delete schedule?",
               isPresented: Binding(get: { pendingDeleteOffsets != nil },
                                    set: { if !$0 { pendingDeleteOffsets = nil } }),
               presenting: pendingDeleteOffsets) { offsets in
            Button("Delete", role: .destructive) { performDelete(offsets) }
            Button("Cancel", role: .cancel) { }
        }
        .task {
            authStatus = await NotificationScheduler.currentAuthorizationStatus()
        }
    }

    private func performDelete(_ offsets: IndexSet) {
        for i in offsets { context.delete(schedules[i]) }
        try? context.save()
        Task { await NotificationScheduler.reschedule(in: context) }
    }
}

// MARK: - Row

private struct ScheduleRow: View {
    let schedule: NotificationSchedule

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(timeLabel)
                    .font(.headline)
                    .monospacedDigit()
                if let endLabel {
                    Text("– \(endLabel)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                if !schedule.isEnabled {
                    Text("off")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text(schedule.body)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            HStack(spacing: 4) {
                ForEach(Weekday.allCases) { wd in
                    Text(wd.shortLabel)
                        .font(.caption2.weight(.semibold))
                        .frame(width: 18, height: 18)
                        .foregroundStyle(schedule.weekdays.contains(wd) ? Color.primary : Color.secondary.opacity(0.4))
                }
                if let pillarName = schedule.pillar?.name {
                    Spacer()
                    Text(pillarName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var timeLabel: String { TimeLabel.format(hour: schedule.hour, minute: schedule.minute) }
    private var endLabel: String? {
        guard let h = schedule.endHour, let m = schedule.endMinute else { return nil }
        return TimeLabel.format(hour: h, minute: m)
    }
}

// MARK: - Add sheet

private struct AddScheduleSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \NotificationSchedule.sortOrder) private var schedules: [NotificationSchedule]
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]

    @State private var time: Date = defaultStartTime()
    @State private var hasEnd: Bool = false
    @State private var endTime: Date = defaultEndTime()
    @State private var weekdays: Set<Weekday> = []
    @State private var bodyText: String = ""
    @State private var pillarSelection: PillarChoice = .none
    @State private var isEnabled: Bool = true

    @State private var showDeniedAlert = false

    var body: some View {
        NavigationStack {
            Form {
                ScheduleFormFields(
                    time: $time,
                    hasEnd: $hasEnd,
                    endTime: $endTime,
                    weekdays: $weekdays,
                    bodyText: $bodyText,
                    pillarSelection: $pillarSelection,
                    isEnabled: $isEnabled,
                    pillars: pillars
                )
            }
            .navigationTitle("New schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { Task { await save() } }
                        .disabled(!isValid)
                }
            }
            .alert("Notifications are off",
                   isPresented: $showDeniedAlert) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) { dismiss() }
            } message: {
                Text("Allow notifications in Settings → EightyTwenty → Notifications, then come back to add this schedule.")
            }
        }
    }

    private var isValid: Bool {
        !bodyText.trimmingCharacters(in: .whitespaces).isEmpty && !weekdays.isEmpty
    }

    private func save() async {
        let status = await NotificationScheduler.requestAuthorizationIfNeeded()
        if status == .denied {
            showDeniedAlert = true
            return
        }

        let trimmedBody = bodyText.trimmingCharacters(in: .whitespaces)
        let nextOrder = (schedules.map(\.sortOrder).max() ?? -1) + 1
        let comps = Calendar.current.dateComponents([.hour, .minute], from: time)
        let endComps: DateComponents? = hasEnd
            ? Calendar.current.dateComponents([.hour, .minute], from: endTime)
            : nil
        let chosenPillar: Pillar? = {
            if case .pillar(let id) = pillarSelection { return pillars.first { $0.id == id } }
            return nil
        }()

        let schedule = NotificationSchedule(
            hour: comps.hour ?? 9,
            minute: comps.minute ?? 0,
            weekdays: weekdays,
            body: trimmedBody,
            endHour: endComps?.hour,
            endMinute: endComps?.minute,
            pillar: chosenPillar,
            isEnabled: isEnabled,
            sortOrder: nextOrder
        )
        context.insert(schedule)
        try? context.save()
        await NotificationScheduler.reschedule(in: context)
        dismiss()
    }
}

// MARK: - Detail

private struct NotificationScheduleDetail: View {
    @Environment(\.modelContext) private var context
    @Bindable var schedule: NotificationSchedule
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]

    @State private var time: Date = .now
    @State private var hasEnd: Bool = false
    @State private var endTime: Date = .now
    @State private var weekdays: Set<Weekday> = []
    @State private var bodyText: String = ""
    @State private var pillarSelection: PillarChoice = .none
    @State private var isEnabled: Bool = true
    @State private var didLoad: Bool = false

    var body: some View {
        Form {
            ScheduleFormFields(
                time: $time,
                hasEnd: $hasEnd,
                endTime: $endTime,
                weekdays: $weekdays,
                bodyText: $bodyText,
                pillarSelection: $pillarSelection,
                isEnabled: $isEnabled,
                pillars: pillars
            )
        }
        .navigationTitle(timeNavTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .onChange(of: time) { _, _ in commit() }
        .onChange(of: hasEnd) { _, _ in commit() }
        .onChange(of: endTime) { _, _ in commit() }
        .onChange(of: weekdays) { _, _ in commit() }
        .onChange(of: bodyText) { _, _ in commit() }
        .onChange(of: pillarSelection) { _, _ in commit() }
        .onChange(of: isEnabled) { _, _ in commit() }
    }

    private var timeNavTitle: String {
        TimeLabel.format(hour: schedule.hour, minute: schedule.minute)
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        var comps = DateComponents()
        comps.hour = schedule.hour
        comps.minute = schedule.minute
        time = Calendar.current.date(from: comps) ?? .now
        if let h = schedule.endHour, let m = schedule.endMinute {
            hasEnd = true
            var ec = DateComponents()
            ec.hour = h
            ec.minute = m
            endTime = Calendar.current.date(from: ec) ?? .now
        }
        weekdays = schedule.weekdays
        bodyText = schedule.body
        pillarSelection = schedule.pillar.map { .pillar($0.id) } ?? .none
        isEnabled = schedule.isEnabled
    }

    private func commit() {
        guard didLoad else { return }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: time)
        let endComps: DateComponents? = hasEnd
            ? Calendar.current.dateComponents([.hour, .minute], from: endTime)
            : nil
        schedule.hour = comps.hour ?? schedule.hour
        schedule.minute = comps.minute ?? schedule.minute
        schedule.endHour = endComps?.hour
        schedule.endMinute = endComps?.minute
        schedule.weekdays = weekdays
        schedule.body = bodyText.trimmingCharacters(in: .whitespaces)
        schedule.pillar = {
            if case .pillar(let id) = pillarSelection { return pillars.first { $0.id == id } }
            return nil
        }()
        schedule.isEnabled = isEnabled
        try? context.save()
        Task { await NotificationScheduler.reschedule(in: context) }
    }
}

// MARK: - Shared form fields

private struct ScheduleFormFields: View {
    @Binding var time: Date
    @Binding var hasEnd: Bool
    @Binding var endTime: Date
    @Binding var weekdays: Set<Weekday>
    @Binding var bodyText: String
    @Binding var pillarSelection: PillarChoice
    @Binding var isEnabled: Bool
    let pillars: [Pillar]

    var body: some View {
        Section("Time") {
            DatePicker("At", selection: $time, displayedComponents: .hourAndMinute)
            Toggle("Add a window end (display only)", isOn: $hasEnd)
            if hasEnd {
                DatePicker("End", selection: $endTime, displayedComponents: .hourAndMinute)
            }
        }

        Section("Days") {
            HStack(spacing: 6) {
                ForEach(Weekday.allCases) { wd in
                    Button {
                        if weekdays.contains(wd) { weekdays.remove(wd) }
                        else { weekdays.insert(wd) }
                    } label: {
                        Text(wd.shortLabel)
                            .font(.caption.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .background(
                                Circle().fill(weekdays.contains(wd) ? Color.white : Color.clear)
                            )
                            .overlay(Circle().stroke(Color.white.opacity(0.4), lineWidth: 1))
                            .foregroundStyle(weekdays.contains(wd) ? .black : .white)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }

        Section("Body") {
            TextField("e.g. Random conversation now.", text: $bodyText, axis: .vertical)
                .lineLimit(2...4)
            Text("Prefer declarative phrasing — \"Random conversation now.\" rather than \"Did you call X yet?\"")
                .font(.footnote.italic())
                .foregroundStyle(.secondary)
        }

        Section("Process (optional)") {
            Picker("Process", selection: $pillarSelection) {
                Text("None").tag(PillarChoice.none)
                ForEach(pillars) { p in
                    Text(p.name).tag(PillarChoice.pillar(p.id))
                }
            }
        }

        Section {
            Toggle("Enabled", isOn: $isEnabled)
        }
    }
}

// MARK: - Helpers

fileprivate enum PillarChoice: Hashable {
    case none
    case pillar(UUID)
}

enum TimeLabel {
    static func format(hour: Int, minute: Int) -> String {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let date = Calendar.current.date(from: comps) ?? Date()
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

private func defaultStartTime() -> Date {
    var comps = DateComponents()
    comps.hour = 18
    comps.minute = 0
    return Calendar.current.date(from: comps) ?? .now
}

private func defaultEndTime() -> Date {
    var comps = DateComponents()
    comps.hour = 19
    comps.minute = 0
    return Calendar.current.date(from: comps) ?? .now
}
