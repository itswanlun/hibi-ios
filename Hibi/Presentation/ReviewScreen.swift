import SwiftUI

struct MoodReviewScreen: View {
    let entries: [MoodEntry]
    let unrecorded: Int
    let journal: JournalCalendar
    let select: (CalendarDay) -> Void
    @Environment(\.journalTheme) private var theme
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            HStack {
                Text("Mood this month").font(.system(.title2, design: .serif))
                Spacer()
                VStack(alignment: .trailing) {
                    Text(unrecorded, format: .number).font(.title2.monospacedDigit())
                    Text("Not logged").font(.caption).foregroundStyle(.secondary)
                }
            }.padding(.vertical, 16)
            ForEach(Mood.allCases, id: \.self) { mood in
                let count = entries.filter { $0.mood == mood }.count
                HStack(spacing: 12) {
                    MoodMark(mood: mood).frame(width: 26, height: 26)
                    Text(mood.title).font(.subheadline).frame(minWidth: 55, alignment: .leading)
                    GeometryReader { geometry in
                        Rectangle().fill(theme.accent(for: scheme).opacity(0.15))
                            .overlay(alignment: .leading) {
                                Rectangle().fill(theme.accent(for: scheme).opacity(0.65))
                                    .frame(width: entries.isEmpty ? 0 : geometry.size.width * CGFloat(count) / CGFloat(entries.count))
                            }
                    }.frame(height: 6).accessibilityHidden(true)
                    Text(count, format: .number).font(.subheadline.monospacedDigit()).frame(minWidth: 24, alignment: .trailing)
                }.padding(.vertical, 10)
                .accessibilityElement(children: .combine)
            }
            Divider().padding(.vertical, 16)
            Text("Little moments").font(.system(.title2, design: .serif)).padding(.bottom, 12)
            if entries.isEmpty {
                Text("Leave a mood stamp on the calendar. Your days will gather here.")
                    .font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 12)
            }
            ForEach(entries.sorted { $0.date > $1.date }) { entry in
                Button { select(entry.date) } label: {
                    HStack(alignment: .top, spacing: 12) {
                        MoodMark(mood: entry.mood).frame(width: 28, height: 28)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(verbatim: journal.label(journal.date(entry.date), template: "MMMdEEEE"))
                                .font(.caption).foregroundStyle(.secondary)
                            Text(entry.mood.title).font(.subheadline.weight(.medium))
                            if !entry.note.isEmpty { Text(verbatim: entry.note).font(.subheadline).lineLimit(3) }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 14).contentShape(Rectangle())
                }.buttonStyle(.plain)
                Divider()
            }
        }
    }
}

struct ReviewScreen: View {
    let review: MonthlyReview
    let journal: JournalCalendar
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.journalTheme) private var theme
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .subheadline) private var stampSize = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            layout {
                count("Flow", review.flow, status: .occurred)
                count("Pause", review.pause, status: .didNotOccur)
                count("Not logged", review.unrecorded)
            }
            .padding(.vertical, 16)

            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("Last recorded Flow").font(.subheadline.weight(.semibold))
                if let day = review.lastFlow, let elapsed = review.elapsedDays {
                    Text(verbatim: journal.label(journal.date(day), template: "yMMMMd"))
                        .font(.system(.title2, design: .serif))
                    Text("Days to the review date: \(elapsed)")
                        .font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Text("No Flow recorded by this date.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 18)

            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("Average Flow interval").font(.subheadline.weight(.semibold))
                if let mean = review.meanInterval {
                    Text("\(mean, format: .number.precision(.fractionLength(0...1))) days")
                        .font(.system(.title2, design: .serif))
                }
                Text("Shown after two intervals with every day recorded. Each interval counts in the month it ends.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.vertical, 18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func count(_ label: LocalizedStringKey, _ value: Int, status: DailyStatus? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value, format: .number)
                .font(.system(.largeTitle, design: .serif).monospacedDigit())
            HStack(spacing: 5) {
                if let status {
                    StampMark(status: status)
                        .frame(width: stampSize, height: stampSize)
                        .padding(2)
                        .background(theme.tileColor(status, for: scheme), in: RoundedRectangle(cornerRadius: 3))
                }
                Text(label).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value, format: .number))
    }
}
