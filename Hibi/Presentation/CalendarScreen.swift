import SwiftUI
import WidgetKit
import OSLog

private extension CalendarDay {
    static var localToday: Self { Self(instant: .now, timeZone: .current)! }
}

struct CalendarScreen: View {
    let repository: any EntryRepository
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var today = CalendarDay.localToday
    @State private var month = JournalCalendar(locale: .current).monthStart(.localToday)
    @State private var records: [CalendarDay: DailyStatus] = [:]
    @State private var moods: [CalendarDay: MoodEntry] = [:]
    @AppStorage("journalMode") private var mode = JournalMode.body
    @State private var selected: CalendarDay?
    @State private var jumping = false
    @State private var ready = false
    @State private var loadError = false
    @State private var feedback = 0
    @State private var reviewing = false
    @State private var settings = false
    @State private var iconChangeInProgress = false
    @State private var iconChangeFailed = false
    @AppStorage("journalLanguage") private var language = "system"
    @AppStorage("journalAppearance") private var appearance = "system"
    @AppStorage("journalTheme") private var theme = JournalTheme.matchaCream
    @AppStorage("journalRetention") private var retentionValue = 0
    private var retention: Retention { Retention(rawValue: retentionValue) ?? .forever }
    private var activeLocale: Locale { language == "system" ? locale : Locale(identifier: language) }
    private var cutoff: CalendarDay? { retention.cutoff(on: today) }
    private var journal: JournalCalendar { JournalCalendar(locale: activeLocale) }
    private var currentMonth: Date { journal.monthStart(today) }
    private var widgetSnapshot: WidgetSnapshot? {
        guard ready else { return nil }
        return WidgetSnapshot(dayKey: today.key, stamp: records[today],
                       theme: theme.rawValue, appearance: appearance)
    }

    private var paper: Color { theme.paper(for: scheme) }
    private var ink: Color { theme.accent(for: scheme) }

    var body: some View {
        TabView(selection: $reviewing) {
            page(review: false)
                .toolbarBackground(paper, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .tabItem { Label("Calendar", systemImage: "calendar") }.tag(false)
            page(review: true)
                .toolbarBackground(paper, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .tabItem { Label("Review", systemImage: "book") }.tag(true)
        }
        .tint(ink)
        .sheet(isPresented: $settings) {
            SettingsScreen(language: $language, appearance: $appearance, theme: $theme, retention: retention, today: today, records: records, moods: moods) { policy in
                if let day = policy.cutoff(on: today) {
                    try repository.remove(before: day)
                    records = records.filter { $0.key >= day }
                    moods = moods.filter { $0.key >= day }
                }
                retentionValue = policy.rawValue
            } clear: {
                try repository.clear()
                records.removeAll()
                moods.removeAll()
            }
        }
        .sheet(isPresented: $jumping) {
            MonthPicker(month: $month, latest: currentMonth, journal: journal)
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $selected) { day in
            Group {
                if mode == .mood {
                    MoodPicker(dateLabel: journal.label(journal.date(day), template: "yMMMMdEEEE"), entry: moods[day]) { mood, note in
                        refreshDay()
                        guard isAvailable(day) else { selected = nil; return }
                        let entry = mood.map { MoodEntry(date: day, mood: $0, note: note) }
                        if let entry { try repository.saveMood(entry) }
                        else { try repository.removeMood(on: day) }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { moods[day] = entry }
                        feedback += 1
                        selected = nil
                    }
                } else {
                    StampPicker(dateLabel: journal.label(journal.date(day), template: "yMMMMdEEEE"), status: records[day]) { status in
                        refreshDay()
                        guard isAvailable(day) else { selected = nil; return }
                        if let status { try repository.save(DailyEntry(date: day, status: status)) }
                        else { try repository.remove(on: day) }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { records[day] = status }
                        feedback += 1
                        selected = nil
                    }
                }
            }
            .presentationDetents(mode == .mood ? [.large] : [.medium, .large]).presentationDragIndicator(.visible)
            .presentationBackground(paper)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: feedback)
        .onOpenURL { url in
            guard url.scheme == "hibi-journal", url.host == "today" else { return }
            settings = false
            jumping = false
            selected = nil
            reviewing = false
            mode = .body
            refreshDay()
            month = currentMonth
        }
        .task {
            if let savedTheme = UserDefaults.standard.string(forKey: "journalTheme"),
               JournalTheme(rawValue: savedTheme) == nil {
                theme = .matchaCream
            }
            reload()
        }
        .onChange(of: theme, initial: true) { previous, current in
            updateAppIcon(reportFailure: previous != current)
        }
        .alert("The app icon could not be changed.", isPresented: $iconChangeFailed) {
            Button("Retry") { updateAppIcon() }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: widgetSnapshot, initial: true) { _, snapshot in
            if let snapshot, snapshot.publish() {
                WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
            }
        }
        .onChange(of: phase, initial: true) { _, phase in
            if phase == .active {
                refreshDay()
                reload()
                updateAppIcon(reportFailure: false)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in refreshDay(); reload() }
        .alert("The journal could not be opened.", isPresented: $loadError) { Button("Retry") { reload() } }
        .environment(\.journalTheme, theme)
        .environment(\.locale, activeLocale)
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
    }

    private func page(review: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(verbatim: "hibi.").font(.system(.largeTitle, design: .serif).weight(.semibold)).foregroundStyle(ink)
                    Spacer()
                    Button("Today") { refreshDay(); month = currentMonth }.font(.subheadline).frame(minHeight: 44)
                    Button { settings = true } label: {
                        Image(systemName: "gearshape").frame(width: 44, height: 44)
                    }.accessibilityLabel("Settings").disabled(!ready)
                }
                Rectangle().fill(ink).frame(height: 1).accessibilityHidden(true)
                if !review {
                    Text("Every day, a little mark.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
                modeSelector.padding(.top, 18)
                Text(verbatim: journal.label(month, template: "y")).font(.caption.monospacedDigit().weight(.semibold)).foregroundStyle(.secondary).padding(.top, 18)
                HStack {
                    Button { jumping = true } label: {
                        Text(verbatim: journal.label(month, template: "LLLL"))
                            .font(.system(.largeTitle, design: .serif).weight(theme == .matchaCream ? .regular : .medium))
                            .textCase(theme == .matchaCream ? .uppercase : nil)
                            .foregroundStyle(theme == .matchaCream ? ink : .primary)
                            .minimumScaleFactor(0.75)
                    }
                    .accessibilityHint("Choose a month")
                    Spacer()
                    arrow(-1)
                    arrow(1)
                }
                .padding(.bottom, 18)
                if review {
                    if ready, let day = CalendarDay(instant: month, timeZone: .gmt) {
                        if mode == .mood {
                            if let cutoff, day < cutoff {
                                Text("Outside the retention period")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 16)
                            } else {
                                let days = journal.days(in: month).compactMap { $0 }.filter { isAvailable($0) }
                                let entries = days.compactMap { moods[$0] }
                                MoodReviewScreen(entries: entries, unrecorded: days.count - entries.count, journal: journal) { selected = $0 }
                            }
                        } else {
                            ReviewScreen(review: MonthlyReview(month: day, today: today, records: records), journal: journal)
                        }
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 5) {
                        ForEach(0..<7, id: \.self) { offset in
                            let index = (journal.calendar.firstWeekday - 1 + offset) % 7
                            Text(verbatim: journal.calendar.veryShortStandaloneWeekdaySymbols[index])
                                .font(.caption).foregroundStyle(.secondary).padding(.bottom, 12)
                        }
                        let days = journal.days(in: month)
                        ForEach(days.indices, id: \.self) { index in
                            if let day = days[index] { cell(day) }
                            else { Color.clear.accessibilityHidden(true) }
                        }
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 12)
        }
        .background(paper.ignoresSafeArea())
        .buttonStyle(.plain)
    }

    private var modeSelector: some View {
        HStack(spacing: 0) {
            modeButton(.body, title: "Body")
            modeButton(.mood, title: "Mood")
        }
        .overlay(alignment: .bottom) { Rectangle().fill(ink.opacity(0.2)).frame(height: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Journal mode")
    }

    private func modeButton(_ option: JournalMode, title: LocalizedStringKey) -> some View {
        Button { mode = option } label: {
            HStack(spacing: 7) {
                Group {
                    if option == .body {
                        StampMark(status: .occurred)
                    } else {
                        MoodMark(mood: .happy)
                    }
                }
                .frame(width: 18, height: 18)
                .opacity(mode == option ? 1 : 0.45)
                Text(title)
            }
                .font(.subheadline.weight(mode == option ? .semibold : .regular))
                .foregroundStyle(mode == option ? ink : .secondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(mode == option ? ink.opacity(0.06) : .clear)
                .overlay(alignment: .bottom) {
                    if mode == option { Rectangle().fill(ink).frame(height: 2) }
                }
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(mode == option ? .isSelected : [])
    }

    private func updateAppIcon(reportFailure: Bool = true) {
        let app = UIApplication.shared
        guard app.applicationState == .active, app.supportsAlternateIcons, !iconChangeInProgress,
              app.alternateIconName != theme.appIconName else { return }
        let desiredIcon = theme.appIconName
        iconChangeInProgress = true
        Task { @MainActor in
            do {
                try await app.setAlternateIconName(desiredIcon)
                iconChangeInProgress = false
                if theme.appIconName != desiredIcon { updateAppIcon() }
            } catch {
                Logger(subsystem: "app.hibi", category: "AppIcon").error("App icon update failed: \(String(describing: error), privacy: .public)")
                iconChangeInProgress = false
                if theme.appIconName != desiredIcon { updateAppIcon() }
                else if reportFailure { iconChangeFailed = true }
            }
        }
    }

    private func refreshDay() {
        let wasCurrent = month == currentMonth
        today = .localToday
        if wasCurrent || month > currentMonth { month = currentMonth }
    }

    private func reload() {
        do {
            if let cutoff { try repository.remove(before: cutoff) }
            records = Dictionary(uniqueKeysWithValues: try repository.entries().map { ($0.date, $0.status) })
            moods = Dictionary(uniqueKeysWithValues: try repository.moodEntries().map { ($0.date, $0) })
            ready = true
        } catch { ready = false; loadError = true }
    }

    private func arrow(_ offset: Int) -> some View {
        let next = journal.calendar.date(byAdding: .month, value: offset, to: month)!
        return Button { month = next } label: {
            Image(systemName: offset < 0 ? "chevron.left" : "chevron.right").frame(width: 44, height: 44)
        }
        .disabled(next > currentMonth || journal.calendar.component(.era, from: next) != 1)
        .accessibilityLabel(offset < 0 ? Text("Previous month") : Text("Next month"))
    }

    private func isAvailable(_ day: CalendarDay) -> Bool {
        day <= today && (cutoff.map { day >= $0 } ?? true)
    }

    private func cell(_ day: CalendarDay) -> some View {
        Button { selected = day } label: {
            let status = mode == .body ? records[day] : nil
            let mood = mode == .mood ? moods[day] : nil
            let dateInk: Color = if theme.usesColorBlocks, let status {
                theme.stampDateInk(for: status)
            } else {
                day == today ? ink : .primary.opacity(0.75)
            }
            let tile = RoundedRectangle(cornerRadius: 6)
            tile.fill(mood != nil ? ink.opacity(scheme == .dark ? 0.16 : 0.09) : theme.tileColor(status, for: scheme))
                .frame(minHeight: 58)
                .overlay {
                    if let mood {
                        MoodMark(mood: mood.mood)
                            .frame(width: 23, height: 23).offset(y: 4)
                            .id(mood.mood).transition(.scale.combined(with: .opacity))
                    } else if let status {
                        StampMark(status: status)
                            .frame(width: 21, height: 21)
                            .offset(y: 4)
                            .id(status)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if let mood, !mood.note.isEmpty {
                        Circle().fill(ink.opacity(0.6)).frame(width: 3, height: 3).padding(5)
                    }
                }
                .overlay(alignment: .topLeading) {
                    Text(day.day, format: .number)
                        .font(.caption2.monospacedDigit().weight(day == today ? .bold : .regular))
                        .foregroundStyle(dateInk)
                        .overlay(alignment: .bottom) {
                            if day == today {
                                Rectangle()
                                    .fill(dateInk)
                                    .frame(height: 1)
                                    .offset(y: 2)
                            }
                        }
                        .padding(4)
                }
                .contentShape(Rectangle())
        }
        .opacity(day > today ? 0.60 : isAvailable(day) ? 1 : 0.35).disabled(!isAvailable(day) || !ready)
        .accessibilityLabel(day == today
            ? Text("Today, \(journal.label(journal.date(day), template: "yMMMMdEEEE"))")
            : Text(verbatim: journal.label(journal.date(day), template: "yMMMMdEEEE")))
        .accessibilityValue(Text(accessibilityStatus(for: day)))
        .accessibilityIdentifier(day.key)
    }

    private func accessibilityStatus(for day: CalendarDay) -> LocalizedStringKey {
        if day > today { return "Future date" }
        if !isAvailable(day) { return "Outside the retention period" }
        return mode == .mood ? (moods[day]?.mood.title ?? "Not logged") : (records[day]?.title ?? "Not logged")
    }
}

private struct MonthPicker: View {
    @Binding var month: Date
    let latest: Date
    let journal: JournalCalendar
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int
    @State private var number: Int

    init(month: Binding<Date>, latest: Date, journal: JournalCalendar) {
        _month = month
        self.latest = latest
        self.journal = journal
        _year = State(initialValue: journal.calendar.component(.year, from: month.wrappedValue))
        _number = State(initialValue: journal.calendar.component(.month, from: month.wrappedValue))
    }

    private var lastYear: Int { journal.calendar.component(.year, from: latest) }
    private var lastMonth: Int { year == lastYear ? journal.calendar.component(.month, from: latest) : 12 }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Year", selection: $year) {
                    ForEach((1...lastYear).reversed(), id: \.self) { Text(verbatim: String($0)).tag($0) }
                }
                .pickerStyle(.navigationLink)
                Picker("Month", selection: $number) {
                    ForEach(1...lastMonth, id: \.self) {
                        Text(verbatim: journal.calendar.standaloneMonthSymbols[$0 - 1]).tag($0)
                    }
                }
                .pickerStyle(.inline)
            }
            .onChange(of: year) { _, _ in number = min(number, lastMonth) }
            .navigationTitle("Choose a month").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if let day = CalendarDay(year: year, month: min(number, lastMonth), day: 1) {
                            month = journal.monthStart(day)
                        }
                        dismiss()
                    }
                }
            }
        }
    }
}
