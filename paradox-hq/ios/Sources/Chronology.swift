import SwiftUI

// MARK: - Time frames

/// The time frames every count is shown in, the same five as the site (`FRAMES` in the hub's tally.js).
nonisolated enum RecordFrame: String, CaseIterable, Identifiable, Sendable {
    case today, week, month, year, all
    /// The synced setting that holds the choice, the key the site uses too.
    static let key = "projects-frame"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .today: "Today"
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        case .all: "All time"
        }
    }

    /// How far back the line reaches, in days (nil: all of it). The site's `span`.
    var span: Double? {
        switch self {
        case .today: 2
        case .week: 8
        case .month: 31
        case .year: 366
        case .all: nil
        }
    }

    /// Points a day along the line: the zoom. All time is fitted to the history instead.
    var perDay: Double? {
        switch self {
        case .today: 900
        case .week: 160
        case .month: 46
        case .year: 9
        case .all: nil
        }
    }
}

nonisolated extension RecordTally {
    /// "12 versions · 3 with Claude", or nothing when there were none.
    var words: String {
        guard n > 0 else { return "" }
        return "\(n) version\(n == 1 ? "" : "s")" + (c > 0 ? " · \(c) with Claude" : "")
    }
}

/// What each kind of event is called on the line, as on the site.
nonisolated enum MomentKind {
    static func word(_ type: String?) -> String {
        switch type {
        case "started": "Began"
        case "shipped": "Shipped"
        case "released": "Released"
        case "idea": "Idea"
        case "redesign": "Redesign"
        case "milestone": "Milestone"
        default: ""
        }
    }
}

extension MomentKind {
    static func colour(_ type: String?) -> Color {
        switch type {
        case "started", "redesign": Ink.violet
        case "shipped", "released": Ink.ok
        case "idea": Ink.amber
        case "milestone": Ink.head
        default: Ink.muted
        }
    }
}

// MARK: - The line, laid out

/// Where everything on the line goes. The same rules as the site's Chronology (dash/site/js/projects.js),
/// so the iPhone, the iPad and the browser draw one line: time runs evenly, except where events crowd,
/// where the line is drawn longer just enough for each label to have its place; labels take rows that
/// alternate above and below the line, and never overlap.
nonisolated struct ChronologyLayout: Sendable {
    nonisolated struct Placed: Sendable, Identifiable {
        let id: Int
        let moment: RecordMoment
        let x: Double
        let row: Int
        /// The top of its label.
        let y: Double
    }
    nonisolated struct Tick: Sendable, Identifiable {
        var id: Double { x }
        let x: Double
        let text: String
    }

    static let pad = 120.0, label = 190.0, labelHeight = 60.0, rowHeight = 70.0, maxRows = 6.0
    static var gap: Double { ((label + 8) / maxRows).rounded(.up) }

    let placed: [Placed]
    let ticks: [Tick]
    let width: Double
    let height: Double
    let mid: Double
    let now: Double

    /// Noon (UTC) on a YYYY-MM-DD day, in seconds, as the site places events.
    static func noon(_ day: String) -> Double? {
        let parts = day.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))?
            .timeIntervalSince1970
    }

    /// Nil when nothing falls in the time frame. `moments` are newest first, as the server sends them.
    init?(moments: [RecordMoment], frame: RecordFrame, now date: Date = .now) {
        let now = date.timeIntervalSince1970
        let day = 86_400.0
        let list = moments
            .compactMap { m in Self.noon(m.date).map { (m, $0) } }
            .filter { _, t in frame.span.map { now - t < $0 * day } ?? true }
            .sorted { $0.1 < $1.1 }
        guard let earliest = list.first?.1 else { return nil }
        let first = earliest - 12 * 3600
        let days = max(1, (now - first) / day)
        let perDay = frame.perDay ?? max(1.2, 2400 / days)
        func base(_ t: Double) -> Double { Self.pad + (t - first) / day * perDay }

        // Each event at its date, pushed along only as far as the one before it needs.
        var shifts: [(Double, Double)] = []
        var shift = 0.0, previous = -Double.infinity
        var xs: [Double] = []
        for (_, t) in list {
            shift = max(shift, previous + Self.gap - base(t))
            let x = base(t) + shift
            xs.append(x)
            previous = x
            shifts.append((t, shift))
        }
        func at(_ t: Double) -> Double {
            var moved = 0.0
            for (ti, si) in shifts { if ti <= t { moved = si } else { break } }
            return base(t) + moved
        }

        // Rows: each label takes the first row where it clears the one before it.
        var ends: [Double] = []
        var rows: [Int] = []
        for x in xs {
            var row = 0
            while row < ends.count, ends[row] >= x - 8 { row += 1 }
            if row == ends.count { ends.append(0) }
            ends[row] = x + Self.label
            rows.append(row)
        }
        let rowCount = max(1, ends.count)
        let above = Double((rowCount + 1) / 2)
        let mid = 10 + 16 + Self.labelHeight + (above - 1) * Self.rowHeight
        func top(_ row: Int) -> Double {
            row % 2 == 0
                ? mid - 16 - Self.labelHeight - Double(row / 2) * Self.rowHeight
                : mid + 30 + Double(row / 2) * Self.rowHeight
        }
        placed = list.enumerated().map { index, item in
            Placed(id: index, moment: item.0, x: xs[index], row: rows[index], y: top(rows[index]))
        }

        // Months along the line when it is zoomed in far enough, otherwise years.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let start = Date(timeIntervalSince1970: first)
        var marks: [Tick] = []
        let monthName = Date.FormatStyle().month(.abbreviated).locale(Locale(identifier: "en_GB"))
            .timeZone(TimeZone(identifier: "UTC")!)
        if perDay >= 3 {
            var month = utc.date(from: utc.dateComponents([.year, .month], from: start))!
            while month.timeIntervalSince1970 <= now {
                let x = at(month.timeIntervalSince1970)
                let january = utc.component(.month, from: month) == 1
                if x > 0 { marks.append(Tick(x: x, text: january ? String(utc.component(.year, from: month)) : month.formatted(monthName))) }
                month = utc.date(byAdding: .month, value: 1, to: month)!
            }
        } else {
            let from = utc.component(.year, from: start), to = utc.component(.year, from: date)
            for year in from...max(from, to) {
                let t = utc.date(from: DateComponents(year: year, month: 1, day: 1))!.timeIntervalSince1970
                let x = at(t)
                if x > 0 { marks.append(Tick(x: x, text: String(year))) }
            }
        }
        ticks = marks
        self.now = at(now)
        width = max(600, at(now) + Self.pad)
        height = mid + 30 + Double(rowCount / 2) * Self.rowHeight + 10
        self.mid = mid
    }
}

// MARK: - The line, drawn

/// Every event of every project on one straight line, placed by its date; the time frame is the zoom.
/// It opens at today and scrolls back along the line. A tap on an event opens its project.
struct ChronologyLine: View {
    let moments: [RecordMoment]
    let frame: RecordFrame
    let open: (String) -> Void
    @State private var tapped = 0

    var body: some View {
        if let line = ChronologyLayout(moments: moments, frame: frame) {
            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Ink.line)
                        .frame(width: line.width, height: 1)
                        .offset(y: line.mid)
                    ForEach(line.ticks) { tick in
                        Rectangle().fill(Ink.line)
                            .frame(width: 1, height: 8)
                            .offset(x: tick.x, y: line.mid - 4)
                        Text(tick.text)
                            .font(Face.at(11, .semibold))
                            .foregroundStyle(Ink.idle)
                            .fixedSize()
                            .offset(x: tick.x + 3, y: line.mid + 6)
                    }
                    Circle().fill(Ink.ok)
                        .frame(width: 10, height: 10)
                        .offset(x: line.now - 5, y: line.mid - 5)
                        .accessibilityLabel("Now")
                    ForEach(line.placed) { item in
                        event(item, mid: line.mid)
                    }
                }
                .frame(width: line.width, height: line.height, alignment: .topLeading)
            }
            .defaultScrollAnchor(.trailing)
            .scrollIndicators(.hidden)
            .id(frame)
            .sensoryFeedback(.selection, trigger: tapped)
        } else {
            Text("Nothing on the line in this time frame.")
                .font(Face.style(.subheadline))
                .foregroundStyle(Ink.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 18)
        }
    }

    @ViewBuilder
    private func event(_ item: ChronologyLayout.Placed, mid: Double) -> some View {
        let m = item.moment
        let colour = MomentKind.colour(m.type)
        let word = MomentKind.word(m.type)
        let aboveLine = item.y < mid
        let stemTop = aboveLine ? item.y + ChronologyLayout.labelHeight : mid
        let stemHeight = aboveLine ? mid - item.y - ChronologyLayout.labelHeight : item.y - mid
        Rectangle().fill(Ink.line)
            .frame(width: 1, height: max(0, stemHeight))
            .offset(x: item.x, y: stemTop)
        Circle().fill(colour)
            .frame(width: 8, height: 8)
            .offset(x: item.x - 4, y: mid - 4)
        Button {
            tapped += 1
            if let id = m.id { open(id) }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 0) {
                    Text(Self.date(m.date))
                        .foregroundStyle(Ink.muted)
                    if !word.isEmpty {
                        Text(" · ").foregroundStyle(Ink.muted)
                        Text(word).foregroundStyle(colour)
                    }
                }
                .font(Face.at(11, .semibold))
                Text(m.name ?? "")
                    .font(Face.at(14, .semibold))
                    .foregroundStyle(Ink.head)
                Text(m.text ?? "")
                    .font(Face.at(12))
                    .foregroundStyle(Ink.body)
            }
            .lineLimit(1)
            .frame(width: ChronologyLayout.label - 14, height: ChronologyLayout.labelHeight, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: item.x, y: item.y)
        .accessibilityLabel("\(m.name ?? ""), \(Self.date(m.date)): \(m.text ?? "")")
    }

    /// "11 Dec 26", as the site writes it.
    static func date(_ day: String) -> String {
        guard let t = ChronologyLayout.noon(day) else { return day }
        return Date(timeIntervalSince1970: t).formatted(
            Date.FormatStyle().day().month(.abbreviated).year(.twoDigits)
                .locale(Locale(identifier: "en_GB")).timeZone(TimeZone(identifier: "UTC")!))
    }
}

// MARK: - The frame picker and the totals

/// Today · Week · Month · Year · All time, saved to the synced setting, then the totals in that frame.
struct FrameBar: View {
    @Environment(RecordStore.self) private var record
    @Environment(CloudSync.self) private var cloud

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Time frame", selection: Binding(get: { record.frame }, set: { record.choose($0, cloud: cloud) })) {
                ForEach(RecordFrame.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: record.frame)
            if let totals = record.file?.totals {
                let tally = totals[record.frame]
                HStack(alignment: .firstTextBaseline) {
                    Text("\(tally.n) versions")
                        .figure(22, value: Double(tally.n))
                        .foregroundStyle(Ink.head)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text("\(tally.c) with Claude" + (totals.first.map { " · since \(Self.month($0))" } ?? ""))
                        .font(Face.style(.footnote))
                        .foregroundStyle(Ink.muted)
                        .multilineTextAlignment(.trailing)
                }
            }
            if let counted = record.file?.counted, counted.complete == false {
                Text("Reading the full history: \(counted.read ?? 0) of \(counted.repos ?? 0) repos so far"
                     + (counted.problem.map { " (\($0))" } ?? "") + ". The longer frames fill in as it goes.")
                    .font(Face.style(.caption))
                    .foregroundStyle(Ink.muted)
            }
        }
    }

    static func month(_ day: String) -> String {
        guard let t = ChronologyLayout.noon(day) else { return day }
        return Date(timeIntervalSince1970: t).formatted(
            Date.FormatStyle().month(.abbreviated).year()
                .locale(Locale(identifier: "en_GB")).timeZone(TimeZone(identifier: "UTC")!))
    }
}
