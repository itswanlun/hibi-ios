import SwiftUI
import WidgetKit

private struct JournalEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?

    var theme: JournalTheme {
        snapshot.flatMap { JournalTheme(rawValue: $0.theme) } ?? .matchaCream
    }

    var stamp: DailyStatus? {
        guard let snapshot, snapshot.dayKey == CalendarDay(instant: date, timeZone: .current)?.key else { return nil }
        return snapshot.stamp
    }
}

private struct JournalTimeline: TimelineProvider {
    func placeholder(in context: Context) -> JournalEntry { JournalEntry(date: .now, snapshot: nil) }

    func getSnapshot(in context: Context, completion: @escaping (JournalEntry) -> Void) {
        completion(JournalEntry(date: .now, snapshot: context.isPreview ? nil : WidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<JournalEntry>) -> Void) {
        let now = Date.now
        let snapshot = WidgetSnapshot.load()
        let nextDay = Calendar.autoupdatingCurrent.dateInterval(of: .day, for: now)?.end ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: [
            JournalEntry(date: now, snapshot: snapshot),
            JournalEntry(date: nextDay, snapshot: snapshot)
        ], policy: .after(nextDay)))
    }
}

private struct JournalWidgetView: View {
    let entry: JournalEntry
    @Environment(\.colorScheme) private var systemScheme

    private var scheme: ColorScheme {
        switch entry.snapshot?.appearance {
        case "light": .light
        case "dark": .dark
        default: systemScheme
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: "hibi.")
                .font(.system(.headline, design: .serif))
            Rectangle().frame(height: 1).accessibilityHidden(true)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Text(entry.date, format: .dateTime.month(.wide).day())
                    .font(.system(.title2, design: .serif))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Spacer(minLength: 0)
                if let stamp = entry.stamp {
                    StampMark(status: stamp)
                        .frame(width: 23, height: 23)
                        .padding(5)
                        .background(entry.theme.tileColor(stamp, for: scheme), in: RoundedRectangle(cornerRadius: 6))
                        .accessibilityHidden(false)
                        .accessibilityLabel(stamp.title)
                }
            }
            if let stamp = entry.stamp {
                Text(stamp.title).font(.caption)
            } else {
                Text("Open today").font(.caption)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(entry.theme.accent(for: scheme))
        .environment(\.colorScheme, scheme)
        .environment(\.journalTheme, entry.theme)
        .containerBackground(for: .widget) { entry.theme.paper(for: scheme) }
        .widgetURL(URL(string: "hibi-journal://today"))
    }
}

@main
struct HibiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: JournalTimeline()) { entry in
            JournalWidgetView(entry: entry)
        }
        .configurationDisplayName("hibi.")
        .description("Open your journal to today.")
        .supportedFamilies([.systemSmall])
    }
}
