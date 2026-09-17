import Foundation

// Shared only for user-selected artwork data, never for a background service.
enum PersonalPaintings {
    static let group = "group.com.example.yijian"
    static var root: URL? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else { return nil }
        #if DEBUG
        // Ad-hoc preview cannot obtain an App Group grant. Debug entitlements grant
        // only this dedicated home-relative directory; Release has no exception.
        return container.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Application Support/YijianPersonalArt", isDirectory: true)
        #else
        return container.appendingPathComponent("Paintings", isDirectory: true)
        #endif
    }
    struct State: Codable {
        var version = 1
        var disabled: Set<String> = []
        var replacements: [String: PaintingArtwork] = [:]
        var imports: [PaintingArtwork] = []
        var removedImports: [PaintingArtwork]? = nil
    }
    static func read(at root: URL? = root) -> State {
        guard let root, let data = try? Data(contentsOf: root.appendingPathComponent("library.json")), let state = try? JSONDecoder().decode(State.self, from: data), state.version == 1 else { return State() }
        return state
    }
    static func write(_ state: State, at root: URL) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: root.appendingPathComponent("library.json"), options: .atomic)
    }
    static func validFile(_ file: String) -> Bool { !file.isEmpty && file == URL(fileURLWithPath: file).lastPathComponent && !file.contains("..") && !file.contains("/") }
}
