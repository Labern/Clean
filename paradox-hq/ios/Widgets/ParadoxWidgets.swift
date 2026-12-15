import WidgetKit
import SwiftUI

struct TakingsEntry: TimelineEntry {
    let date: Date
    /// Nil until the app is signed in: the widget is then only the mark.
    let snapshot: WidgetSnapshot?
}

struct TakingsProvider: TimelineProvider {
    func placeholder(in context: Context) -> TakingsEntry {
        TakingsEntry(date: .now, snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (TakingsEntry) -> Void) {
        completion(TakingsEntry(date: .now, snapshot: WidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<TakingsEntry>) -> Void) {
        let now = Date()
        let entry = TakingsEntry(date: now, snapshot: WidgetSnapshot.load())
        // The app reloads the widgets whenever it has new figures. This only makes
        // sure "today" goes back to nothing once the day turns.
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(min(midnight, now.addingTimeInterval(3600)))))
    }
}

struct TakingsView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TakingsEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, !snapshot.example {
                figures(snapshot)
            } else if let snapshot = entry.snapshot, family == .systemLarge || family == .systemExtraLarge {
                // No figures from Stripe yet: what's next, and no invented money.
                WidgetLines(lines: snapshot.lines ?? [], most: 7)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                WidgetClosed(family: family)
            }
        }
        .containerBackground(for: .widget) { Color.black }
    }

    @ViewBuilder
    private func figures(_ snapshot: WidgetSnapshot) -> some View {
        switch family {
        case .systemMedium: WidgetMedium(snapshot: snapshot)
        case .systemLarge: WidgetLarge(snapshot: snapshot)
        case .systemExtraLarge: WidgetExtraLarge(snapshot: snapshot)
        case .accessoryRectangular: WidgetLockRect(snapshot: snapshot)
        case .accessoryCircular: WidgetLockCircle(snapshot: snapshot)
        case .accessoryInline: Text("\(Money.string(snapshot.todayValue(), currency: snapshot.currency)) today")
        default: WidgetSmall(snapshot: snapshot)
        }
    }
}

struct TakingsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "takings", provider: TakingsProvider()) { entry in
            TakingsView(entry: entry)
        }
        .configurationDisplayName("PARADOX")
        .description("Today's takings, the month, and what needs you.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

@main
struct ParadoxWidgets: WidgetBundle {
    var body: some Widget {
        TakingsWidget()
    }
}
