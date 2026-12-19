import SwiftUI

extension Retention {
    var title: LocalizedStringKey {
        switch self {
        case .forever: return "Keep forever"
        case .twelve: return "Latest 12 months"
        case .six: return "Latest 6 months"
        case .three: return "Latest 3 months"
        }
    }
}

struct SettingsScreen: View {
    @Binding var language: String
    @Binding var appearance: String
    @Binding var theme: JournalTheme
    let retention: Retention
    let today: CalendarDay
    let records: [CalendarDay: DailyStatus]
    let moods: [CalendarDay: MoodEntry]
    let apply: (Retention) throws -> Void
    let clear: () throws -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale
    @State private var pending: Retention?
    @State private var confirmClear = false
    @State private var failed = false

    private var paper: Color { theme.paper(for: scheme) }
    private var ink: Color { theme.accent(for: scheme) }

    var body: some View {
        NavigationStack {
            List {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Settings")
                        .font(.system(.largeTitle, design: .serif))
                        .foregroundStyle(ink)
                        .accessibilityAddTraits(.isHeader)
                    Rectangle().fill(ink).frame(height: 1).accessibilityHidden(true)
                }
                .padding(.bottom, 8)
                .listRowSeparator(.hidden)
                .listRowBackground(paper)

                Section {
                    Picker("Language", selection: $language) {
                        Text("System").tag("system")
                        Text(verbatim: "繁體中文").tag("zh-Hant")
                        Text(verbatim: "English").tag("en")
                        Text(verbatim: "日本語").tag("ja")
                    }
                    NavigationLink {
                        themeChoices
                    } label: {
                        HStack {
                            Text("Theme")
                            Spacer()
                            Text(theme.title).foregroundStyle(.secondary)
                            swatches(for: theme)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Theme")
                        .accessibilityValue(Text(theme.title))
                    }
                    Picker("Appearance", selection: $appearance) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                }
                .listRowBackground(paper)
                Section {
                    Picker("Keep records", selection: Binding(get: { retention }, set: choose)) {
                        ForEach(Retention.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                } header: { sectionTitle("Data retention") } footer: {
                    Text("The current month is included. Older body and mood records, including notes, are permanently removed as each new month begins.")
                }
                .listRowBackground(paper)
                Section {
                    Button("Clear all records", role: .destructive) { confirmClear = true }.disabled(records.isEmpty && moods.isEmpty)
                }
                .listRowBackground(paper)
                Section {
                    Text("Every day, a little mark.")
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
                } header: { sectionTitle("About hibi.") }
                .listRowBackground(paper)
            }
            .listStyle(.plain)
            .pickerStyle(.menu)
            .scrollContentBackground(.hidden)
            .background(paper.ignoresSafeArea())
            .tint(ink)
            .toolbarBackground(paper, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("Change data retention?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending) { policy in
                Button("Apply", role: .destructive) { perform { try apply(policy) } }
                Button("Cancel", role: .cancel) {}
            } message: { policy in
                if let day = policy.cutoff(on: today) {
                    let calendar = JournalCalendar(locale: locale)
                    let date = calendar.label(calendar.date(day), template: "yMMMMd")
                    let count = records.keys.filter { $0 < day }.count + moods.keys.filter { $0 < day }.count
                    Text("Stamps before \(date) will be permanently removed. Affected records: \(count).")
                }
            }
            .alert("Clear all records?", isPresented: $confirmClear) {
                Button("Clear all records", role: .destructive) { perform(clear) }
                Button("Cancel", role: .cancel) {}
            } message: { Text("All body and mood records, including notes, will be permanently removed from this journal.") }
            .alert("Your change could not be saved.", isPresented: $failed) { Button("OK") {} }
        }
    }

    private var themeChoices: some View {
        List(JournalTheme.allCases, id: \.self) { option in
            Button {
                theme = option
            } label: {
                HStack {
                    Text(option.title).foregroundStyle(.primary)
                    Spacer()
                    swatches(for: option)
                    Image(systemName: "checkmark")
                        .foregroundStyle(ink)
                        .opacity(option == theme ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(option == theme ? .isSelected : [])
            .listRowBackground(paper)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(paper.ignoresSafeArea())
        .navigationTitle("Theme")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private func swatches(for option: JournalTheme) -> some View {
        HStack(spacing: 3) {
            swatch(option.paper(for: scheme))
            swatch(option.tileColor(.occurred, for: scheme))
            swatch(option.tileColor(.didNotOccur, for: scheme))
        }
        .accessibilityHidden(true)
    }

    private func swatch(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color)
            .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(.primary.opacity(0.20)) }
            .frame(width: 14, height: 16)
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(.title3, design: .serif))
            .foregroundStyle(ink)
            .textCase(nil)
            .padding(.vertical, 6)
    }

    private func choose(_ policy: Retention) {
        guard policy != retention else { return }
        if policy != .forever && (retention == .forever || policy.rawValue < retention.rawValue) {
            pending = policy
        } else { perform { try apply(policy) } }
    }

    private func perform(_ action: () throws -> Void) {
        do { try action() } catch { failed = true }
    }
}
