import SwiftUI

// Everything being worked on, in one reading: what matters most, what is moving, what one thing is holding
// up, what is buried and since when, what never started, and life off the screen. The same groups, from the
// same fields, as `summarise` in dash/site/lib/ledger.js, so every client says the same. Worked out from the
// record each time it is drawn.

nonisolated struct RecordSummary: Equatable, Sendable {
    nonisolated struct Month: Equatable, Sendable {
        /// YYYY-MM, or "" for projects with no date.
        var month: String
        var projects: [RecordProject]
    }
    var top: [RecordProject] = []
    var active: [RecordProject] = []
    var waiting: [RecordProject] = []
    var buried: [Month] = []
    var resting: [RecordProject] = []
    var ideas: [RecordProject] = []
    var life: [RecordProject] = []

    /// Every project is in exactly one group; archived ones and those inside another are in none.
    init(_ all: [RecordProject], now: Date = .now) {
        var deep: [RecordProject] = []
        let day = { (p: RecordProject) in String((p.lastDay ?? "").prefix(10)) }
        let newest = all.filter { $0.status != "archived" && !$0.isInside }
            .sorted { day($0) != day($1) ? day($0) > day($1) : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        for project in newest {
            let tags = project.tags ?? []
            let left = project.idle(now: now).map { $0 >= Records.quietAfter } ?? true
            if project.isLife { life.append(project) }
            else if tags.contains("top") { top.append(project) }
            else if tags.contains("waiting") { waiting.append(project) }
            else if project.status == "idea" { ideas.append(project) }
            else if project.status == "paused" || (project.status == "building" && left) { deep.append(project) }
            else if left { resting.append(project) }
            else { active.append(project) }
        }
        for project in deep {
            let month = String(day(project).prefix(7))
            if let at = buried.firstIndex(where: { $0.month == month }) { buried[at].projects.append(project) }
            else { buried.append(Month(month: month, projects: [project])) }
        }
    }

    static func title(_ month: String, now: Date = .now) -> String {
        guard let date = Records.day(month + "-01") else { return "Not dated" }
        let thisYear = Calendar.current.isDate(date, equalTo: now, toGranularity: .year)
        return thisYear ? date.formatted(.dateTime.month(.wide)) : date.formatted(.dateTime.month(.wide).year())
    }

    /// The same as plain text, to paste anywhere.
    var text: String {
        func part(_ title: String, _ projects: [RecordProject], _ said: (RecordProject) -> String?) -> String {
            guard !projects.isEmpty else { return "" }
            return ([title] + projects.map { p in
                let words = said(p) ?? ""
                return "- \(p.name)" + (words.isEmpty ? "" : ": \(words)")
            }).joined(separator: "\n")
        }
        let months = buried.isEmpty ? "" : (["Buried"] + buried.map { "- \(Self.title($0.month)): \($0.projects.map(\.name).joined(separator: ", "))" }).joined(separator: "\n")
        return [part("What matters most", top, \.next), part("Active now", active, \.stage),
                part("Built, waiting on one thing", waiting, \.next), months,
                part("Live, left alone", resting) { _ in nil }, part("Never started", ideas) { _ in nil },
                part("Away from the screen", life, \.stage)]
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
}

extension RecordProject {
    /// Off the screen (the car, the house): on the Summary only, and never counted as a thing made.
    nonisolated var isLife: Bool { kind == "life" }
}

/// The Summary on screen, at any width. Every name opens its project.
struct SummaryView: View {
    let projects: [RecordProject]
    let open: (String) -> Void
    @State private var copied = 0
    @State private var showing = false

    var body: some View {
        let summary = RecordSummary(projects)
        VStack(alignment: .leading, spacing: 22) {
            CardFlow {
                ForEach(summary.top) { project in
                    Button { open(project.id) } label: {
                        Card {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("What matters most")
                                    .font(Face.style(.footnote, .semibold))
                                    .foregroundStyle(Ink.violet)
                                Text(project.name)
                                    .font(Face.style(.title2, .semibold))
                                    .foregroundStyle(Ink.head)
                                if let next = project.next, !next.isEmpty {
                                    Text(next).foregroundStyle(Ink.body)
                                }
                            }
                            .multilineTextAlignment(.leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .pointer()
                }
                lines("Active now", summary.active, \.stage, idle: true)
                lines("Built, waiting on one thing", summary.waiting, \.next)
                if !summary.buried.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Buried", trailing: "\(summary.buried.reduce(0) { $0 + $1.projects.count })")
                        Card(padding: 0) {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(summary.buried.enumerated()), id: \.element.month) { index, month in
                                    if index > 0 { Hairline() }
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(RecordSummary.title(month.month))
                                            .font(Face.style(.caption))
                                            .foregroundStyle(Ink.muted)
                                            .padding(.top, 10)
                                        names(month.projects)
                                    }
                                    .padding(.horizontal, 14)
                                }
                            }
                        }
                    }
                }
                lines("Live, left alone", summary.resting) { _ in nil }
                lines("Never started", summary.ideas) { _ in nil }
                lines("Away from the screen", summary.life, \.stage)
            }
            if !projects.isEmpty {
                Button {
                    UIPasteboard.general.string = summary.text
                    copied += 1
                    showing = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.6))
                        showing = false
                    }
                } label: {
                    Label(showing ? "Copied" : "Copy the summary", systemImage: showing ? "checkmark" : "doc.on.doc")
                        .font(Face.style(.subheadline))
                        .foregroundStyle(Ink.muted)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.success, trigger: copied)
            }
        }
    }

    @ViewBuilder
    private func lines(_ title: String, _ some: [RecordProject], idle: Bool = false, _ said: @escaping (RecordProject) -> String?) -> some View {
        if !some.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: title, trailing: "\(some.count)")
                Card(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(some.enumerated()), id: \.element.id) { index, project in
                            if index > 0 { Hairline() }
                            Button { open(project.id) } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(project.name)
                                            .font(Face.style(.body, .semibold))
                                            .foregroundStyle(Ink.head)
                                        if let words = said(project), !words.isEmpty {
                                            Text(words)
                                                .font(Face.style(.subheadline))
                                                .foregroundStyle(Ink.body)
                                        }
                                    }
                                    .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    if idle, let days = project.idle() {
                                        Text(days <= 0 ? "Today" : days == 1 ? "Yesterday" : "\(days) days")
                                            .font(Face.style(.caption))
                                            .monospacedDigit()
                                            .foregroundStyle(Ink.muted)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointer()
                        }
                    }
                }
            }
        }
    }

    private func lines(_ title: String, _ some: [RecordProject], _ said: KeyPath<RecordProject, String?>, idle: Bool = false) -> some View {
        lines(title, some, idle: idle) { $0[keyPath: said] }
    }

    private func names(_ some: [RecordProject]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(some) { project in
                Button { open(project.id) } label: {
                    Text(project.name)
                        .font(Face.style(.body, .semibold))
                        .foregroundStyle(Ink.head)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointer()
            }
        }
    }
}
