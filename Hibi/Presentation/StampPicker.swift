import SwiftUI

struct MoodPicker: View {
    let dateLabel: String
    let entry: MoodEntry?
    let save: (Mood?, String) throws -> Void
    @State private var mood: Mood?
    @State private var note: String
    @State private var failed = false
    @State private var confirmDiscard = false
    @Environment(\.journalTheme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss

    init(dateLabel: String, entry: MoodEntry?, save: @escaping (Mood?, String) throws -> Void) {
        self.dateLabel = dateLabel
        self.entry = entry
        self.save = save
        _mood = State(initialValue: entry?.mood)
        _note = State(initialValue: entry?.note ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Mood").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel") {
                        if hasChanges { confirmDiscard = true }
                        else { dismiss() }
                    }.frame(minHeight: 44)
                }
                Text(verbatim: dateLabel).font(.system(.title2, design: .serif))
                Rectangle().fill(theme.accent(for: scheme)).frame(height: 1)
                Text("What feeling would you leave for today?").font(.subheadline).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 140 : 82), spacing: 10)], spacing: 10) {
                    ForEach(Mood.allCases, id: \.self) { option in
                        Button { mood = option } label: {
                            VStack(spacing: 8) {
                                MoodMark(mood: option).frame(width: 36, height: 36)
                                Text(option.title).font(.subheadline)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(theme.accent(for: scheme).opacity(mood == option ? 0.12 : 0.035))
                            .overlay(Rectangle().strokeBorder(theme.accent(for: scheme).opacity(mood == option ? 0.85 : 0.2), lineWidth: mood == option ? 2 : 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(mood == option ? .isSelected : [])
                    }
                }
                TextField("A little about today (optional)", text: $note, axis: .vertical)
                    .lineLimit(3...6).padding(12)
                    .overlay(Rectangle().strokeBorder(.secondary.opacity(0.25)))
                HStack {
                    if entry != nil {
                        Button("Remove stamp", role: .destructive) { apply(nil) }.frame(minHeight: 44)
                    }
                    Spacer()
                    Button("Save") { apply(mood) }
                        .font(.headline).frame(minWidth: 80, minHeight: 44)
                        .disabled(mood == nil)
                }
            }.padding(24).padding(.top, 12)
        }
        .tint(theme.accent(for: scheme))
        .interactiveDismissDisabled(hasChanges)
        .confirmationDialog("Discard unsaved changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        }
        .alert("Your change could not be saved.", isPresented: $failed) { Button("OK") {} }
    }

    private var hasChanges: Bool {
        mood != entry?.mood || note != (entry?.note ?? "")
    }

    private func apply(_ value: Mood?) {
        do { try save(value, note.trimmingCharacters(in: .whitespacesAndNewlines)) }
        catch { failed = true }
    }
}

struct StampPicker: View {
    let dateLabel: String
    let status: DailyStatus?
    let save: (DailyStatus?) throws -> Void
    @AppStorage("hasUsedStamps") private var used = false
    @State private var failed = false
    @Environment(\.dynamicTypeSize) private var typeSize

    @Environment(\.journalTheme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(verbatim: dateLabel).font(.system(.title2, design: .serif))
                if !used {
                    Text("Use Flow for a day with a bowel movement and Pause for a day without one.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
                layout {
                    choice(.occurred)
                    choice(.didNotOccur)
                }
                if status != nil {
                    Button("Remove stamp") { apply(nil) }.frame(minHeight: 44)
                }
            }.padding(24).padding(.top, 12)
        }
        .alert("Your change could not be saved.", isPresented: $failed) { Button("OK") {} }
    }

    private func choice(_ option: DailyStatus) -> some View {
        Button { apply(option) } label: {
            VStack {
                StampMark(status: option)
                    .frame(width: 52, height: 52)
                    .background(theme.usesColorBlocks ? theme.stampPaper(for: option) : .clear,
                                in: RoundedRectangle(cornerRadius: 6))
                Text(option.title).font(.headline)
            }.padding().frame(maxWidth: .infinity)
                .overlay(Rectangle().strokeBorder(.secondary.opacity(status == option ? 0.8 : 0.25), lineWidth: status == option ? 2 : 1))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(status == option ? .isSelected : [])
    }

    private func apply(_ option: DailyStatus?) {
        do { try save(option); used = true } catch { failed = true }
    }
}
