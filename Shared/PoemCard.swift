import SwiftUI
import AppKit

struct PoemCard: View {
    let poem: Poem
    var compact = false
    var spacious = false
    var ink = false
    var showSeal = false
    var poetryFont: PoetryFont = .songti
    var highlightEndings = false
    var accent: PoetryAccent = .vermilion
    private var secondary: Color { ink ? .white.opacity(0.65) : .secondary }
    @ScaledMetric(relativeTo: .title2) private var textSize = 25

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                if showSeal {
                    PoetrySeal().frame(width: 16, height: 18)
                } else {
                    RoundedRectangle(cornerRadius: 2).fill(secondary.opacity(0.5))
                        .frame(width: 3, height: 11)
                }
                Text("一笺").font(.system(size: 11, weight: .medium)).tracking(3)
                    .foregroundStyle(secondary)
                Spacer()
            }
            Spacer(minLength: compact ? 10 : 18)
            VStack(alignment: .leading, spacing: spacious ? 22 : 10) {
                ForEach(poem.lines, id: \.self) { line in
                    PoetryText(text: line, highlight: highlightEndings, accent: accent, ink: ink, nativeRuns: true)
                        .font(poetryFont.font(size: compact ? min(textSize, 21) : (spacious ? textSize * 1.3 : textSize)))
                        .tracking(compact ? 1 : 3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .foregroundStyle(ink ? Color.white.opacity(0.94) : Color.primary)
            Spacer(minLength: compact ? 10 : 18)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(poem.dynasty) · \(poem.author)")
                    .font(.system(size: 11, weight: .medium)).tracking(1)
                if !compact {
                    Text("《\(poem.title)》").font(.system(size: 10)).tracking(1)
                }
            }
            .foregroundStyle(secondary)
        }
        .padding(compact ? 17 : (spacious ? 30 : 24))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(poem.lines.joined(separator: "，"))。\(poem.dynasty)代，\(poem.author)，\(poem.title)")
    }
}

struct GlassBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var body: some View {
        ZStack {
            if reduceTransparency {
                Rectangle().fill(scheme == .dark ? Color(white: 0.13) : Color(white: 0.96))
            } else {
                Rectangle().fill(.ultraThinMaterial)
                LinearGradient(colors: [.white.opacity(scheme == .dark ? 0.08 : 0.35), .clear],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }
}

struct InkBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var body: some View {
        ZStack {
            Rectangle().fill(Color(white: 0.09))
            if !reduceTransparency {
                Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
                LinearGradient(colors: [.white.opacity(0.08), .clear, .black.opacity(0.18)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }
}

// Cropped directly from the selected app logo, keeping its vermilion texture.
struct PoetrySeal: View {
    private static let image: NSImage = {
        guard let url = Bundle.main.url(forResource: "PoetrySeal", withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return NSImage(size: .zero) }
        return image
    }()
    var body: some View {
        Image(nsImage: Self.image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 2)).accessibilityHidden(true)
    }
}

extension PoetryFont {
    func font(size: Double) -> Font {
        switch self {
        case .songti: return .custom("Songti SC", size: size)
        case .hiragino: return .custom("Hiragino Sans GB", size: size)
        case .system: return .system(size: size)
        }
    }
}
extension PoetryAccent {
    func color(dark: Bool) -> Color {
        switch self {
        case .vermilion: return dark ? Color(red: 0.96, green: 0.47, blue: 0.37) : Color(red: 0.70, green: 0.22, blue: 0.16)
        case .rose: return dark ? Color(red: 0.94, green: 0.49, blue: 0.59) : Color(red: 0.64, green: 0.24, blue: 0.34)
        case .ochre: return dark ? Color(red: 0.89, green: 0.66, blue: 0.35) : Color(red: 0.53, green: 0.34, blue: 0.13)
        }
    }
}
struct PoetryText: View {
    let text: String
    var highlight = false
    var accent: PoetryAccent = .vermilion
    var ink = false
    var nativeRuns = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        (nativeRuns ? nativeText : attributedText)
            .id("\(accent.rawValue)-\(highlight)-\(ink)-\(scheme == .dark)")
    }
    // Build only the representation used by this view. Widgets keep native color runs.
    private var attributedText: Text {
        var attributed = AttributedString(text)
        if highlight {
            let offsets = PoetryEndings.offsets(in: text)
            for offset in offsets {
                let start = attributed.characters.index(attributed.startIndex, offsetBy: offset)
                let end = attributed.characters.index(after: start)
                attributed[start..<end].foregroundColor = accent.color(dark: ink || scheme == .dark)
            }
        }
        return Text(attributed)
    }
    // Use explicit native Text color runs for the widget archive, instead of attributed-color runs.
    private var nativeText: Text {
        guard highlight else { return Text(text) }
        let endings = PoetryEndings.offsets(in: text)
        var result = Text(""), normal = ""
        for (offset, character) in text.enumerated() {
            if endings.contains(offset) {
                result = result + Text(normal) + Text(String(character)).foregroundColor(accent.color(dark: ink || scheme == .dark))
                normal = ""
            } else { normal.append(character) }
        }
        return result + Text(normal)
    }

}
