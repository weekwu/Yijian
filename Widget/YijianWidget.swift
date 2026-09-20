import SwiftUI
import WidgetKit
import AppIntents
import OSLog

struct Selection: Codable {
    let anchor: Date
    let index: Int
    static func load(key: String) -> Selection {
        guard let data = UserDefaults.standard.data(forKey: key),
              let selection = try? JSONDecoder().decode(Selection.self, from: data) else {
            let selection = Selection(anchor: .now, index: initialIndex(for: key))
            if let data = try? JSONEncoder().encode(selection) {
                UserDefaults.standard.set(data, forKey: key)
            }
            return selection
        }
        return selection
    }

    // Swift's Hasher changes between processes. FNV-1a gives a small, stable seed so
    // newly placed cards start at different points without storing extra data.
    static func initialIndex(for key: String) -> Int {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return Int(hash % UInt64(Poetry.poems.count))
    }
}

struct NextPoemIntent: AppIntent {
    static var title: LocalizedStringResource = "换一笺"
    static var openAppWhenRun = false
    @Parameter(title: "诗笺分组") var key: String
    @Parameter(title: "下一首") var nextIndex: Int
    init() {}
    init(key: String, nextIndex: Int) { self.key = key; self.nextIndex = nextIndex }
    func perform() async throws -> some IntentResult {
        let selection = Selection(anchor: .now, index: nextIndex % Poetry.poems.count)
        UserDefaults.standard.set(try JSONEncoder().encode(selection), forKey: key)
        // WidgetKit refreshes the card that invoked this interactive intent. Avoid a
        // global reload here: it needlessly wakes and redraws every other card.
        return .result()
    }
}

struct PoetryEntry: TimelineEntry {
    let date: Date
    let poem: Poem
    let key: String
    var poetryFont: PoetryFont = .songti
    var highlightEndings = false
    var accent: PoetryAccent = .vermilion
    var randomOrder = true
    var showSeal = false
    var showSearch = true
    var artwork: PaintingArtwork? = nil
    var nextIndex: Int {
        let current = Poetry.poems.firstIndex(of: poem) ?? 0
        if randomOrder { return (current + Int.random(in: 1..<Poetry.poems.count)) % Poetry.poems.count }
        return (current + 1) % Poetry.poems.count
    }
}

struct PoetryProvider: AppIntentTimelineProvider {
    let ink: Bool
    func recommendations() -> [AppIntentRecommendation<PoetryConfiguration>] {
        [AppIntentRecommendation(intent: PoetryConfiguration(), description: "一笺 · 默认配置")]
    }
    func placeholder(in context: Context) -> PoetryEntry {
        PoetryEntry(date: .now, poem: Poetry.poems[0], key: "preview")
    }
    func snapshot(for configuration: PoetryConfiguration, in context: Context) async -> PoetryEntry {
        #if DEBUG
        Logger(subsystem: "com.example.yijian.widget", category: "Appearance").notice("build16 inputFont=\(configuration.fontChoice ?? "unset", privacy: .public) inputColor=\(configuration.endingColor ?? "unset", privacy: .public) configuration font=\(configuration.poetryFont.rawValue, privacy: .public) accent=\(configuration.accent.rawValue, privacy: .public) highlight=\(configuration.highlightEndings, privacy: .public)")
        #endif
        let key = storageKey(configuration)
        let selection = Selection.load(key: key)
        let date = Date()
        return PoetryEntry(date: date, poem: context.isPreview ? Poetry.poems[0] : selectedPoem(at: date, configuration: configuration, selection: selection), key: key, poetryFont: configuration.poetryFont, highlightEndings: configuration.highlightEndings, accent: configuration.accent, randomOrder: configuration.randomOrder, showSeal: configuration.showSeal, showSearch: configuration.showSearch, artwork: configuration.showPainting ? PaintingLibrary.artwork(at: date, interval: configuration.frequency.seconds, anchor: selection.anchor, startIndex: selection.index) : nil)
    }
    func timeline(for configuration: PoetryConfiguration, in context: Context) async -> Timeline<PoetryEntry> {
        #if DEBUG
        Logger(subsystem: "com.example.yijian.widget", category: "Appearance").notice("build16 inputFont=\(configuration.fontChoice ?? "unset", privacy: .public) inputColor=\(configuration.endingColor ?? "unset", privacy: .public) configuration font=\(configuration.poetryFont.rawValue, privacy: .public) accent=\(configuration.accent.rawValue, privacy: .public) highlight=\(configuration.highlightEndings, privacy: .public)")
        #endif
        return Timeline(entries: entries(starting: .now, configuration: configuration), policy: .atEnd)
    }
    // One path builds live and future entries, keeping appearance attached to every date.
    func entries(starting date: Date, configuration: PoetryConfiguration) -> [PoetryEntry] {
        let key = storageKey(configuration)
        let selection = Selection.load(key: key)
        // Read user library once per request; entries retain metadata only.
        let artworks = configuration.showPainting ? PaintingLibrary.artworks : []
        return Poetry.dates(starting: date, interval: configuration.frequency.seconds, anchor: selection.anchor).map {
            PoetryEntry(date: $0, poem: selectedPoem(at: $0, configuration: configuration, selection: selection), key: key, poetryFont: configuration.poetryFont, highlightEndings: configuration.highlightEndings, accent: configuration.accent, randomOrder: configuration.randomOrder, showSeal: configuration.showSeal, showSearch: configuration.showSearch, artwork: configuration.showPainting ? PaintingLibrary.artwork(at: $0, interval: configuration.frequency.seconds, anchor: selection.anchor, startIndex: selection.index, items: artworks) : nil)
        }
    }
    private func selectedPoem(at date: Date, configuration: PoetryConfiguration, selection: Selection) -> Poem {
        if configuration.randomOrder {
            return Poetry.randomPoem(at: date, interval: configuration.frequency.seconds, anchor: selection.anchor, startIndex: selection.index)
        }
        return Poetry.poem(at: date, interval: configuration.frequency.seconds, anchor: selection.anchor, startIndex: selection.index)
    }
    private func storageKey(_ configuration: PoetryConfiguration) -> String {
        "selection.v3.\(ink ? "ink" : "glass").\(configuration.resolvedCardSlot.rawValue)"
    }
}

struct PoetryWidgetView: View {
    let entry: PoetryEntry
    var ink = false
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    private var paintingMode: Bool { family == .systemLarge && entry.artwork != nil }
    var body: some View {
        #if DEBUG
        let _ = Logger(subsystem: "com.example.yijian.widget", category: "Appearance").notice("render accent=\(entry.accent.rawValue, privacy: .public) mode=\(String(describing: renderingMode), privacy: .public)")
        #endif
        Button(intent: NextPoemIntent(key: entry.key, nextIndex: entry.nextIndex)) {
            Group {
                if paintingMode, let artwork = entry.artwork {
                    PaintingPoemCard(poem: entry.poem, artwork: artwork, ink: ink, showSeal: entry.showSeal, showSearch: entry.showSearch, poetryFont: entry.poetryFont, highlightEndings: entry.highlightEndings, accent: entry.accent)
                } else {
                    PoemCard(poem: entry.poem, compact: family == .systemSmall, spacious: family == .systemLarge, ink: ink, showSeal: entry.showSeal, poetryFont: entry.poetryFont, highlightEndings: entry.highlightEndings, accent: entry.accent)
                }
            }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tint(entry.accent.color(dark: ink))
        .accessibilityLabel("\(entry.poem.lines.joined(separator: "，"))。\(entry.poem.dynasty)代，\(entry.poem.author)")
        .accessibilityHint("轻点换一笺，不打开 App")
        .overlay(alignment: .topTrailing) {
            if entry.showSearch && paintingMode {
                GeometryReader { geometry in
                    Link(destination: entry.poem.detailURL) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(ink ? Color.white.opacity(0.65) : Color.secondary)
                            .frame(width: 24, height: 24).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("查看《\(entry.poem.title)》")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.trailing, 22).padding(.top, geometry.size.height * 0.48 + 8)
                }
            } else if entry.showSearch {
                Link(destination: entry.poem.detailURL) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ink ? Color.white.opacity(0.65) : Color.secondary)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看《\(entry.poem.title)》")
                .accessibilityHint("打开 App 阅读全诗、收藏或搜索")
                .padding(.trailing, family == .systemSmall ? 10 : (family == .systemLarge ? 23 : 17))
                .padding(.top, family == .systemSmall ? 10 : (family == .systemLarge ? 23 : 17))
            }
        }
        .widgetURL(entry.poem.detailURL)
        .containerBackground(for: .widget) {
            if ink { InkBackground() } else { GlassBackground() }
        }
    }
}

struct YijianWidget: Widget {
    let kind = "YijianPoetry"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: PoetryConfiguration.self, provider: PoetryProvider(ink: false)) { entry in
            PoetryWidgetView(entry: entry)
        }
        .configurationDisplayName("一笺")
        .description("轻点换一笺，轮换频率可设置。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
        .containerBackgroundRemovable(true)
    }
}

struct InkPoetryWidget: Widget {
    let kind = "YijianPoetryInk"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: PoetryConfiguration.self, provider: PoetryProvider(ink: true)) { entry in
            PoetryWidgetView(entry: entry, ink: true)
        }
        .configurationDisplayName("一笺 · 墨色")
        .description("深色玻璃诗笺，轻点换一首。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
        .containerBackgroundRemovable(false)
    }
}

@main struct PoetryWidgets: WidgetBundle {
    var body: some Widget { YijianWidget(); InkPoetryWidget() }
}
