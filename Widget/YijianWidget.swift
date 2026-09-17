import SwiftUI
import WidgetKit
import AppIntents

// Choices are stored by WidgetKit; no host app or shared App Group is needed.
enum RotationFrequency: String, AppEnum {
    case hourly, threeHours, sixHours, daily
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "轮换频率"
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .hourly: "每小时", .threeHours: "每三小时", .sixHours: "每六小时", .daily: "每天"
    ]
    var seconds: TimeInterval {
        switch self { case .hourly: 3600; case .threeHours: 10800; case .sixHours: 21600; case .daily: 86400 }
    }
}

extension PoetryFont: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "诗词字体"
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [.songti: "宋体", .hiragino: "冬青黑体", .system: "系统黑体"]
}
extension PoetryAccent: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "句末颜色"
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [.vermilion: "朱红", .rose: "胭脂", .ochre: "赭金"]
}

struct PoetryConfiguration: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "一笺设置"
    static var description = IntentDescription("选择自动轮换频率。轻点诗笺可立即换一首。")
    @Parameter(title: "诗词字体", default: .songti) var poetryFont: PoetryFont
    @Parameter(title: "句末点色", default: false) var highlightEndings: Bool
    @Parameter(title: "句末颜色", default: .vermilion) var accent: PoetryAccent
    @Parameter(title: "轮换频率", default: .threeHours) var frequency: RotationFrequency
    @Parameter(title: "随机换诗", default: true) var randomOrder: Bool
    @Parameter(title: "显示印章", default: false) var showSeal: Bool
    @Parameter(title: "显示详情按钮", default: true) var showSearch: Bool
}

struct Selection: Codable {
    let anchor: Date
    let index: Int
    static func load(key: String) -> Selection {
        guard let data = UserDefaults.standard.data(forKey: key),
              let selection = try? JSONDecoder().decode(Selection.self, from: data) else {
            return Selection(anchor: Date(timeIntervalSince1970: 0), index: 0)
        }
        return selection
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
        // Button intents also trigger a system timeline reload after completion.
        WidgetCenter.shared.reloadAllTimelines()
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
    var nextIndex: Int {
        let current = Poetry.poems.firstIndex(of: poem) ?? 0
        if randomOrder { return (current + Int.random(in: 1..<Poetry.poems.count)) % Poetry.poems.count }
        return (current + 1) % Poetry.poems.count
    }
}

struct PoetryProvider: AppIntentTimelineProvider {
    let ink: Bool
    func placeholder(in context: Context) -> PoetryEntry {
        PoetryEntry(date: .now, poem: Poetry.poems[0], key: "preview")
    }
    func snapshot(for configuration: PoetryConfiguration, in context: Context) async -> PoetryEntry {
        let key = storageKey(configuration)
        let selection = Selection.load(key: key)
        let date = Date()
        return PoetryEntry(date: date, poem: context.isPreview ? Poetry.poems[0] : selectedPoem(at: date, configuration: configuration, selection: selection), key: key, poetryFont: configuration.poetryFont, highlightEndings: configuration.highlightEndings, accent: configuration.accent, randomOrder: configuration.randomOrder, showSeal: configuration.showSeal, showSearch: configuration.showSearch)
    }
    func timeline(for configuration: PoetryConfiguration, in context: Context) async -> Timeline<PoetryEntry> {
        let key = storageKey(configuration)
        let selection = Selection.load(key: key)
        let interval = configuration.frequency.seconds
        let entries = Poetry.dates(starting: .now, interval: interval, anchor: selection.anchor).map {
            PoetryEntry(date: $0, poem: selectedPoem(at: $0, configuration: configuration, selection: selection), key: key, poetryFont: configuration.poetryFont, highlightEndings: configuration.highlightEndings, accent: configuration.accent, randomOrder: configuration.randomOrder, showSeal: configuration.showSeal, showSearch: configuration.showSearch)
        }
        return Timeline(entries: entries, policy: .atEnd)
    }
    private func selectedPoem(at date: Date, configuration: PoetryConfiguration, selection: Selection) -> Poem {
        if configuration.randomOrder {
            return Poetry.randomPoem(at: date, interval: configuration.frequency.seconds, anchor: selection.anchor, startIndex: selection.index)
        }
        return Poetry.poem(at: date, interval: configuration.frequency.seconds, anchor: selection.anchor, startIndex: selection.index)
    }
    private func storageKey(_ configuration: PoetryConfiguration) -> String {
        "selection.\(ink ? "ink" : "glass").\(configuration.frequency.rawValue).\(configuration.randomOrder ? "random" : "ordered")"
    }
}

struct PoetryWidgetView: View {
    let entry: PoetryEntry
    var ink = false
    @Environment(\.widgetFamily) private var family
    var body: some View {
        Button(intent: NextPoemIntent(key: entry.key, nextIndex: entry.nextIndex)) {
            PoemCard(poem: entry.poem, compact: family == .systemSmall, spacious: family == .systemLarge, ink: ink, showSeal: entry.showSeal, poetryFont: entry.poetryFont, highlightEndings: entry.highlightEndings, accent: entry.accent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(entry.poem.lines.joined(separator: "，"))。\(entry.poem.dynasty)代，\(entry.poem.author)")
        .accessibilityHint("轻点换一笺，不打开 App")
        .overlay(alignment: .topTrailing) {
            if entry.showSearch {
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
