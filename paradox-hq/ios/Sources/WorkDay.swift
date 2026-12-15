import SwiftUI

/// A whole day picked on the Work card, midnight to midnight where the phone is, graphed by the hour.
/// Kept as "2026-12-09" in `work-on`; empty is today (or the last 24 hours). The site's `dayCard`.
nonisolated struct WorkDay: Equatable, Sendable {
    static let key = "work-on"

    var start: Date
    /// The end of the day, or now while it is still going.
    var end: Date
    /// The hour the graph ends on: the day's last, so all 24 bars are its own.
    var lastHour: Date

    init?(_ text: String, now: Date, calendar: Calendar) {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard text.count == 10, parts.count == 3,
              let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              Self.name(day, calendar) == text, day <= now,
              let next = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
        start = day
        end = min(next.addingTimeInterval(-0.001), now)
        lastHour = next.addingTimeInterval(-1)
    }

    /// "2026-12-09"
    static func name(_ date: Date, _ calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// What picking a date keeps: today is today, never a fixed day that goes stale at midnight.
    static func kept(_ date: Date, now: Date, calendar: Calendar) -> String {
        calendar.startOfDay(for: date) >= calendar.startOfDay(for: now) ? "" : name(date, calendar)
    }

    /// The six days before today, newest first.
    static func recent(now: Date, calendar: Calendar) -> [Date] {
        (1...6).compactMap { calendar.date(byAdding: .day, value: -$0, to: calendar.startOfDay(for: now)) }
    }
}

/// The chip at the bottom left of the Work card: Today, Last 24 hours, or any day.
struct DayPicker: View {
    @Binding var span: WorkSpan
    @Binding var rolling: Bool
    @Binding var on: String
    @State private var calendarOpen = false
    @State private var date = Date.now

    private var calendar: Calendar { .current }

    var body: some View {
        let day = span == .day ? WorkDay(on, now: .now, calendar: calendar) : nil
        Menu {
            choice("Today", chosen: day == nil && !rolling) { pick(rolling: false) }
            choice("Last 24 hours", chosen: day == nil && rolling) { pick(rolling: true) }
            Divider()
            ForEach(WorkDay.recent(now: .now, calendar: calendar), id: \.self) { past in
                choice(calendar.isDateInYesterday(past) ? "Yesterday" : past.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                       chosen: day?.start == past) { pick(past) }
            }
            Divider()
            Button("Any day", systemImage: "calendar") {
                date = day?.start ?? .now
                calendarOpen = true
            }
        } label: {
            Label(day.map { $0.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) }
                    ?? (rolling ? (span == .day ? "Last 24 hours" : "Rolling") : "Today"),
                  systemImage: day == nil && rolling ? "clock.arrow.circlepath" : "calendar")
                .font(Face.style(.caption, .semibold))
                .foregroundStyle(Ink.body)
                .padding(.horizontal, 10)
                .frame(minHeight: 30)
                .background(Ink.surface2, in: Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
        .sensoryFeedback(.selection, trigger: rolling)
        .accessibilityLabel("Choose the day")
        .sheet(isPresented: $calendarOpen) {
            NavigationStack {
                DatePicker("Day", selection: $date, in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(Ink.violet)
                    .padding(.horizontal, 16)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(Ink.ground)
                    .navigationTitle("Any day")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { calendarOpen = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Show") { calendarOpen = false; pick(date) }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func choice(_ title: String, chosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if chosen { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
    }

    private func pick(rolling next: Bool) {
        withAnimation(.snappy) { rolling = next; on = ""; span = .day }
    }

    private func pick(_ date: Date) {
        withAnimation(.snappy) {
            on = WorkDay.kept(date, now: .now, calendar: calendar)
            if on.isEmpty { rolling = false }
            span = .day
        }
    }
}
