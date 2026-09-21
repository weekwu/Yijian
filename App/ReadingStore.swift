import Foundation
import Combine

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var name: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }
}

// Favorites and navigation stay in the host app sandbox, without a background service.
final class ReadingStore: ObservableObject {
    @Published private(set) var poem: Poem
    @Published private(set) var favorites: Set<String>
    @Published private(set) var history: [String] = []
    @Published var randomOrder: Bool { didSet { defaults.set(randomOrder, forKey: "randomOrder") } }
    @Published var fontSize: Double { didSet { defaults.set(fontSize, forKey: "readingFontSize") } }
    @Published var showSeal: Bool { didSet { defaults.set(showSeal, forKey: "readingSeal") } }
    @Published var showCollections: Bool { didSet {
        defaults.set(showCollections, forKey: "showCollections")
        if !showCollections { collection = "" }
    } }
    @Published var collection: String { didSet { defaults.set(collection, forKey: "poemCollection") } }
    @Published var poetryFont: PoetryFont { didSet { defaults.set(poetryFont.rawValue, forKey: "poetryFont") } }
    @Published var highlightEndings: Bool { didSet { defaults.set(highlightEndings, forKey: "highlightEndings") } }
    @Published var accent: PoetryAccent { didSet { defaults.set(accent.rawValue, forKey: "poetryAccent") } }
    @Published var appearance: AppAppearance { didSet { defaults.set(appearance.rawValue, forKey: "appAppearance") } }
    @Published private(set) var searchRequest = 0
    private let tags: [String: [String]]
    private let defaults: UserDefaults
    private let fullPoems: [String: String]
    init(defaults: UserDefaults = .standard, fullPoems: [String: String]? = nil, collections: [String: [String]]? = nil) {
        self.defaults = defaults
        poetryFont = PoetryFont(rawValue: defaults.string(forKey: "poetryFont") ?? "") ?? .songti
        highlightEndings = defaults.bool(forKey: "highlightEndings")
        accent = PoetryAccent(rawValue: defaults.string(forKey: "poetryAccent") ?? "") ?? .vermilion
        appearance = AppAppearance(rawValue: defaults.string(forKey: "appAppearance") ?? "") ?? .system
        let loadedTags: [String:[String]]
        if let collections { loadedTags = collections }
        else if let url = Bundle.main.url(forResource: "PoemCollections", withExtension: "json"),
                let data = try? Data(contentsOf: url),
                let decoded = try? JSONDecoder().decode([String:[String]].self, from: data) { loadedTags = decoded }
        else { loadedTags = [:] }
        tags = loadedTags
        let displayCollections = defaults.object(forKey: "showCollections") as? Bool ?? true
        showCollections = displayCollections
        let savedCollection = defaults.string(forKey: "poemCollection") ?? ""
        collection = displayCollections && loadedTags.values.contains(where: { $0.contains(savedCollection) }) ? savedCollection : ""
        randomOrder = defaults.object(forKey: "randomOrder") as? Bool ?? true
        fontSize = min(30, max(17, defaults.object(forKey: "readingFontSize") as? Double ?? 21))
        showSeal = defaults.object(forKey: "readingSeal") as? Bool ?? true
        history = Array((defaults.stringArray(forKey: "readingHistory") ?? []).filter { id in Poetry.poems.contains { $0.id == id } }.suffix(5))
        favorites = Set(defaults.stringArray(forKey: "favorites") ?? [])
        let last = defaults.string(forKey: "lastRead")
        poem = Poetry.poems.first { $0.id == last } ?? Poetry.poems[0]
        if let fullPoems { self.fullPoems = fullPoems }
        else if let url = Bundle.main.url(forResource: "FullPoems", withExtension: "json"),
                let data = try? Data(contentsOf: url),
                let poems = try? JSONDecoder().decode([String:String].self, from: data) { self.fullPoems = poems }
        else { self.fullPoems = [:] }
    }
    var fullText: String? { fullPoems[poem.id] }
    var isFavorite: Bool { favorites.contains(poem.id) }
    func select(_ next: Poem) {
        guard next.id != poem.id else { return }
        history.append(poem.id)
        history = Array(history.suffix(5))
        defaults.set(history, forKey: "readingHistory")
        poem = next
        defaults.set(next.id, forKey: "lastRead")
    }
    func open(_ url: URL) {
        if let next = Poem.fromDetailURL(url) { select(next) }
    }
    func previous() {
        guard let id = history.popLast(), let next = Poetry.poems.first(where: { $0.id == id }) else { return }
        poem = next
        defaults.set(history, forKey: "readingHistory")
        defaults.set(id, forKey: "lastRead")
    }
    var collections: [String] { Set(tags.values.flatMap { $0 }).sorted() }
    func collections(for poem: Poem) -> [String] { tags[poem.id] ?? [] }
    func poems(matching query: String = "", favoritesOnly: Bool = false) -> [Poem] {
        Poetry.poems.filter { poem in
            (collection.isEmpty || collections(for: poem).contains(collection)) &&
            (!favoritesOnly || favorites.contains(poem.id)) &&
            (query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || "\(poem.title) \(poem.author) \(fullPoems[poem.id] ?? poem.lines.joined())".localizedStandardContains(query.trimmingCharacters(in: .whitespacesAndNewlines)))
        }
    }
    func next(in scope: [Poem]? = nil) {
        let pool = scope ?? poems()
        guard !pool.isEmpty else { return }
        let index = pool.firstIndex(of: poem)
        if randomOrder {
            let recent = Set(history + [poem.id])
            let candidates = pool.filter { !recent.contains($0.id) }
            // Small filtered pools can exhaust recent history; still avoid the current poem.
            if let next = (candidates.isEmpty ? pool.filter { $0.id != poem.id } : candidates).randomElement() { select(next) }
        } else { select(pool[index.map { ($0 + 1) % pool.count } ?? 0]) }
    }
    func toggleFavorite() {
        if isFavorite { favorites.remove(poem.id) } else { favorites.insert(poem.id) }
        defaults.set(favorites.sorted(), forKey: "favorites")
    }
    func requestSearch() { searchRequest &+= 1 }
    func exportFavorites() throws -> Data {
        let records = Poetry.poems.filter { favorites.contains($0.id) }.map {
            FavoriteRecord(id: $0.id, title: $0.title, author: $0.author)
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(FavoriteBackup(version: 1, poems: records))
    }
    @discardableResult func importFavorites(_ data: Data) throws -> FavoriteImportReport {
        guard data.count <= 2_000_000 else { throw FavoriteBackupError.tooLarge }
        let backup: FavoriteBackup
        do { backup = try JSONDecoder().decode(FavoriteBackup.self, from: data) }
        catch { throw FavoriteBackupError.invalid }
        guard backup.version == 1 else { throw FavoriteBackupError.version }
        var resolved = Set<String>(), unknown = 0
        for record in backup.poems {
            if let match = Poetry.poems.first(where: { $0.id == record.id }) ??
                Poetry.poems.first(where: { $0.author == record.author && $0.title == record.title }) {
                resolved.insert(match.id)
            } else { unknown += 1 }
        }
        let added = resolved.subtracting(favorites).count
        favorites.formUnion(resolved)
        defaults.set(favorites.sorted(), forKey: "favorites")
        return FavoriteImportReport(added: added, existing: resolved.count - added, unknown: unknown)
    }
    var copyText: String {
        "《\(poem.title)》\n\(poem.dynasty) · \(poem.author)\n\(fullText ?? poem.lines.joined(separator: "，"))"
    }
}

struct FavoriteRecord: Codable { let id: String; let title: String; let author: String }
struct FavoriteBackup: Codable { let version: Int; let poems: [FavoriteRecord] }
struct FavoriteImportReport { let added: Int; let existing: Int; let unknown: Int }
enum FavoriteBackupError: LocalizedError {
    case invalid, version, tooLarge
    var errorDescription: String? {
        switch self {
        case .invalid: "这不是有效的一笺收藏备份。现有收藏保持不变。"
        case .version: "此备份版本暂不支持。现有收藏保持不变。"
        case .tooLarge: "备份文件超过 2MB，请选择一笺导出的收藏文件。"
        }
    }
}
