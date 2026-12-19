import SwiftUI

extension Mood {
    var title: LocalizedStringKey {
        switch self {
        case .happy: "Happy"
        case .calm: "Calm"
        case .low: "Low"
        case .anxious: "Anxious"
        case .angry: "Angry"
        }
    }
}

// Small botanical and weather marks, printed in the journal's own ink.
struct MoodMark: View {
    let mood: Mood
    @Environment(\.journalTheme) private var theme
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            let unit = min(size.width, size.height) / 32
            context.scaleBy(x: unit, y: unit)
            var path = Path()
            switch mood {
            case .happy:
                path.addEllipse(in: CGRect(x: -6, y: -6, width: 12, height: 12))
                for ray in 0..<8 {
                    let angle = Double(ray) * .pi / 4
                    path.move(to: CGPoint(x: cos(angle) * 10, y: sin(angle) * 10))
                    path.addLine(to: CGPoint(x: cos(angle) * 13, y: sin(angle) * 13))
                }
            case .calm:
                for y in [-7.0, 0, 7] {
                    path.move(to: CGPoint(x: -12, y: y))
                    path.addCurve(to: CGPoint(x: 12, y: y), control1: CGPoint(x: -4, y: y - 6), control2: CGPoint(x: 4, y: y + 6))
                }
            case .low:
                path.move(to: CGPoint(x: 0, y: -13))
                path.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: -18, y: 5), control2: CGPoint(x: -10, y: 12))
                path.addCurve(to: CGPoint(x: 0, y: -13), control1: CGPoint(x: 10, y: 12), control2: CGPoint(x: 18, y: 5))
            case .anxious:
                path.move(to: CGPoint(x: -12, y: 5))
                path.addCurve(to: CGPoint(x: 10, y: 3), control1: CGPoint(x: -12, y: -16), control2: CGPoint(x: 14, y: -15))
                path.addCurve(to: CGPoint(x: -5, y: 2), control1: CGPoint(x: 6, y: 15), control2: CGPoint(x: -12, y: 10))
                path.addCurve(to: CGPoint(x: 4, y: 1), control1: CGPoint(x: 0, y: -5), control2: CGPoint(x: 8, y: -5))
            case .angry:
                path.move(to: CGPoint(x: 3, y: -13))
                for point in [CGPoint(x: -9, y: 2), CGPoint(x: 0, y: 2), CGPoint(x: -3, y: 13), CGPoint(x: 10, y: -3), CGPoint(x: 1, y: -3)] {
                    path.addLine(to: point)
                }
                path.closeSubpath()
            }
            context.stroke(path, with: .color(theme.accent(for: scheme)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

enum JournalTheme: String, CaseIterable {
    case editorial
    case colorBlock
    case vermilion
    case pinePeach = "violet"
    case inkMint
    case matchaCream
    case galleryWall
    case hygge

    var title: LocalizedStringKey {
        switch self {
        case .editorial: "Editorial"
        case .colorBlock: "Color Block"
        case .vermilion: "Vermilion & Pink"
        case .pinePeach: "Pine & Peach"
        case .inkMint: "Ink & Mint"
        case .matchaCream: "Matcha & Cream"
        case .galleryWall: "Gallery Wall"
        case .hygge: "Hygge"
        }
    }

    var appIconName: String? {
        switch self {
        case .matchaCream: nil
        case .editorial: "IconEditorial"
        case .colorBlock: "IconColorBlock"
        case .vermilion: "IconVermilion"
        case .pinePeach: "IconPinePeach"
        case .inkMint: "IconInkMint"
        case .galleryWall: "IconGalleryWall"
        case .hygge: "IconHygge"
        }
    }

    var usesColorBlocks: Bool { self != .editorial }

    private var palette: (light: Color, dark: Color) {
        switch self {
        case .editorial:
            (.white, .black)
        case .colorBlock:
            (Color(red: 0.91, green: 0.72, blue: 0.23), Color(red: 0.16, green: 0.27, blue: 0.79))
        case .vermilion:
            (Color(red: 1, green: 0.68, blue: 0.79), Color(red: 0.70, green: 0.17, blue: 0.12))
        case .pinePeach:
            (Color(red: 1, green: 0.74, blue: 0.56), Color(red: 0.13, green: 0.34, blue: 0.26))
        case .hygge:
            (Color(red: 0.89, green: 0.77, blue: 0.64), Color(red: 0.78, green: 0.84, blue: 0.86))
        case .galleryWall:
            (Color(red: 0.77, green: 0.37, blue: 0.25), Color(red: 0.12, green: 0.29, blue: 0.62))
        case .matchaCream:
            (Color(red: 0.98, green: 0.94, blue: 0.81), Color(red: 0.09, green: 0.34, blue: 0.23))
        case .inkMint:
            (Color(red: 0.45, green: 0.90, blue: 0.73), Color(red: 0.10, green: 0.24, blue: 0.34))
        }
    }

    func paper(for scheme: ColorScheme) -> Color {
        if self == .matchaCream && scheme == .light {
            return Color(red: 0.96, green: 0.94, blue: 0.92)
        }
        if self == .hygge {
            return scheme == .dark
                ? Color(red: 0.15, green: 0.13, blue: 0.12)
                : Color(red: 0.97, green: 0.94, blue: 0.88)
        }
        if self == .galleryWall {
            return scheme == .dark
                ? Color(red: 0.15, green: 0.12, blue: 0.10)
                : Color(red: 0.97, green: 0.93, blue: 0.87)
        }
        return scheme == .dark ? Color(white: 0.09) : Color(white: 0.98)
    }

    func accent(for scheme: ColorScheme) -> Color {
        if self == .hygge && scheme == .light { return Color(red: 0.37, green: 0.25, blue: 0.18) }
        if self == .galleryWall && scheme == .dark { return Color(red: 1, green: 0.85, blue: 0.53) }
        return scheme == .dark ? palette.light : palette.dark
    }

    func stampInk(for status: DailyStatus) -> Color {
        let colors: (flow: Color, pause: Color) = switch self {
        case .editorial: (.black, .white)
        case .matchaCream: (palette.dark, palette.dark)
        case .hygge: (Color(red: 0.47, green: 0.26, blue: 0.17), Color(red: 0.24, green: 0.37, blue: 0.43))
        case .galleryWall: (Color(red: 1, green: 0.94, blue: 0.65), Color(red: 0.98, green: 0.93, blue: 0.84))
        case .colorBlock: (Color(red: 0.12, green: 0.20, blue: 0.64), Color(red: 1, green: 0.84, blue: 0.40))
        case .vermilion: (Color(red: 0.57, green: 0.10, blue: 0.08), Color(red: 1, green: 0.76, blue: 0.85))
        case .pinePeach: (Color(red: 0.09, green: 0.30, blue: 0.22), Color(red: 1, green: 0.74, blue: 0.56))
        case .inkMint: (Color(red: 0.06, green: 0.24, blue: 0.34), Color(red: 0.53, green: 0.93, blue: 0.77))
        }
        return status == .occurred ? colors.flow : colors.pause
    }

    func stampPaper(for status: DailyStatus) -> Color {
        if self == .matchaCream && status == .didNotOccur {
            return Color(red: 0.82, green: 0.88, blue: 0.80)
        }
        return status == .occurred ? palette.light : palette.dark
    }

    func tileColor(_ status: DailyStatus?, for scheme: ColorScheme) -> Color {
        if usesColorBlocks, let status { return stampPaper(for: status) }
        return switch (scheme, status) {
        case (.dark, .occurred): Color(red: 0.25, green: 0.19, blue: 0.18)
        case (.dark, .didNotOccur): Color(red: 0.17, green: 0.21, blue: 0.25)
        case (.dark, _): Color(white: 0.16)
        case (_, .occurred): Color(red: 0.93, green: 0.85, blue: 0.82)
        case (_, .didNotOccur): Color(red: 0.88, green: 0.90, blue: 0.95)
        case (_, nil): Color(white: 0.92)
        }
    }

    func stampDateInk(for status: DailyStatus) -> Color {
        status == .occurred || self == .matchaCream || self == .hygge ? .black : .white
    }
}

private struct JournalThemeKey: EnvironmentKey {
    static let defaultValue = JournalTheme.matchaCream
}

extension EnvironmentValues {
    var journalTheme: JournalTheme {
        get { self[JournalThemeKey.self] }
        set { self[JournalThemeKey.self] = newValue }
    }
}

extension DailyStatus {
    var title: LocalizedStringKey { self == .occurred ? "Flow" : "Pause" }
}

struct StampMark: View {
    let status: DailyStatus
    @Environment(\.colorScheme) private var scheme

    @Environment(\.journalTheme) private var theme

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 32
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: unit, y: unit)
            let dark = scheme == .dark
            let editorialInk: Color = status == .occurred
                ? Color(red: dark ? 0.82 : 0.77, green: dark ? 0.61 : 0.41, blue: dark ? 0.56 : 0.36)
                : Color(red: dark ? 0.62 : 0.38, green: dark ? 0.73 : 0.54, blue: dark ? 0.80 : 0.75)
            let ink = theme.usesColorBlocks ? theme.stampInk(for: status) : editorialInk
            if status == .occurred {
                var flower = Path()
                for petal in 0..<5 {
                    let angle = Double(petal) * 2 * .pi / 5 - .pi / 2
                    let x = cos(angle) * 7
                    let y = sin(angle) * 7
                    flower.addEllipse(in: CGRect(x: x - 5, y: y - 5, width: 10, height: 10))
                }
                flower.addEllipse(in: CGRect(x: -6, y: -6, width: 12, height: 12))
                context.fill(flower, with: .color(ink))
                context.blendMode = .destinationOut
                context.fill(Path(ellipseIn: CGRect(x: -2.3, y: -2.3, width: 4.6, height: 4.6)), with: .color(.black))
            } else {
                var star = Path()
                star.move(to: CGPoint(x: 0, y: -13))
                star.addQuadCurve(to: CGPoint(x: 13, y: 0), control: CGPoint(x: 3, y: -3))
                star.addQuadCurve(to: CGPoint(x: 0, y: 13), control: CGPoint(x: 3, y: 3))
                star.addQuadCurve(to: CGPoint(x: -13, y: 0), control: CGPoint(x: -3, y: 3))
                star.addQuadCurve(to: CGPoint(x: 0, y: -13), control: CGPoint(x: -3, y: -3))
                star.closeSubpath()
                context.fill(star, with: .color(ink))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
