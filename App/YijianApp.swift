import SwiftUI
import WidgetKit
import AppKit
import UniformTypeIdentifiers
import OSLog

private typealias ViewState<Value> = SwiftUI.State<Value>

private final class EditMenuCleaner: NSObject, NSMenuDelegate {
    static let shared = EditMenuCleaner()
    func menuWillOpen(_ menu: NSMenu) { AppMenuPolish.trimEditMenu(menu) }
}

private enum AppMenuPolish {
    @MainActor
    static func apply() {
        guard let mainMenu = NSApplication.shared.mainMenu else { return }
        for item in mainMenu.items where ["格式", "Format"].contains(item.title) {
            mainMenu.removeItem(item)
        }
        guard let editMenu = mainMenu.items.first(where: { ["编辑", "Edit"].contains($0.title) })?.submenu else { return }
        editMenu.delegate = EditMenuCleaner.shared
        trimEditMenu(editMenu)
    }

    static func trimEditMenu(_ editMenu: NSMenu) {
        let useful = Set(["复制当前诗词", "粘贴", "全选", "搜索诗词"])
        for item in editMenu.items where !useful.contains(item.title) {
            editMenu.removeItem(item)
        }
    }
}

private extension AppAppearance {
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    @MainActor
    func apply() {
        let next = nsAppearance
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            NSApplication.shared.appearance = next
            for window in NSApplication.shared.windows {
                window.appearance = next
                window.contentView?.appearance = next
                window.contentView?.needsDisplay = true
                window.displayIfNeeded()
            }
        }
    }
}

@main
struct YijianApp: App {
    @StateObject private var reading: ReadingStore
    init() {
        let store = ReadingStore()
        _reading = StateObject(wrappedValue: store)
        store.appearance.apply()
    }
    var body: some Scene {
        WindowGroup("一笺") {
            ReadingView(store: reading)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { AppMenuPolish.apply() }
                    if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"), let icon = NSImage(contentsOf: url) {
                        NSApplication.shared.applicationIconImage = icon
                    }
                    WidgetCenter.shared.reloadAllTimelines()
                    #if DEBUG
                    WidgetCenter.shared.getCurrentConfigurations { result in
                        switch result {
                        case .success(let widgets):
                            for widget in widgets {
                                let configuration = widget.widgetConfigurationIntent(of: PoetryConfiguration.self)
                                Logger(subsystem: "com.example.yijian", category: "WidgetAppearance").notice("kind=\(widget.kind, privacy: .public) configured=\(configuration != nil, privacy: .public) slot=\(configuration?.resolvedCardSlot.rawValue ?? "missing", privacy: .public) font=\(configuration?.poetryFont.rawValue ?? "missing", privacy: .public) accent=\(configuration?.accent.rawValue ?? "missing", privacy: .public) highlight=\(configuration?.highlightEndings ?? false, privacy: .public)")
                            }
                        case .failure:
                            Logger(subsystem: "com.example.yijian", category: "WidgetAppearance").notice("widget configuration query failed")
                        }
                    }
                    #endif
                }
                .onOpenURL { url in
                    reading.open(url)
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
                .onChange(of: reading.appearance) { _, appearance in appearance.apply() }
        }
        .defaultSize(width: 800, height: 620)
        .commands { ReadingCommands(store: reading) }
        Window("画库", id: "paintings") {
            ArtLibraryView()
        }.defaultSize(width: 1000, height: 780)
        Settings {
            ReadingSettings(store: reading)
        }
    }
}

struct ReadingView: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var store: ReadingStore
    @ViewState private var query = ""
    @ViewState private var favoritesOnly = false
    @ViewState private var copied = false
    @FocusState private var searchFocused: Bool
    private var poems: [Poem] { store.poems(matching: query, favoritesOnly: favoritesOnly) }
    var body: some View {
        NavigationSplitView {
            VStack(spacing: 12) {
                Picker("诗库范围", selection: $favoritesOnly) {
                    Text("全部作品").tag(false)
                    Text("收藏").tag(true)
                }.labelsHidden().pickerStyle(.segmented).padding(.horizontal, 12)
                if store.showCollections {
                    Picker("诗集", selection: $store.collection) {
                        Text("全部诗集").tag("")
                        ForEach(store.collections, id: \.self) { name in Text(name).tag(name) }
                    }
                    .labelsHidden().pickerStyle(.menu).controlSize(.small)
                    .padding(.horizontal, 12).accessibilityLabel("诗集筛选")
                }
                List(selection: Binding<String?>(
                    get: { store.poem.id },
                    set: { id in
                        if let poem = poems.first(where: { $0.id == id }) { store.select(poem) }
                    }
                )) {
                    ForEach(poems) { poem in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(poem.title).font(.system(size: 13, weight: .medium))
                            Text("\(poem.dynasty) · \(poem.author)").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                        .tag(poem.id)
                    }
                }.listStyle(.sidebar)
                Text("\(poems.count) 篇").font(.caption).foregroundStyle(.secondary).padding(.bottom, 10)
            }
            .padding(.top, 12)
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } detail: {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 20) {
                        if store.showSeal { PoetrySeal().frame(width: 20, height: 20) }
                        Text(store.poem.title).font(store.poetryFont.font(size: 26)).multilineTextAlignment(.center)
                        Text("\(store.poem.dynasty) · \(store.poem.author)").font(.system(size: 12)).foregroundStyle(.secondary)
                        if store.showCollections && !store.collections(for: store.poem).isEmpty {
                            HStack(spacing: 6) {
                                ForEach(store.collections(for: store.poem), id: \.self) { name in
                                    Button { store.collection = name } label: {
                                        Text(name).font(.system(size: 10)).foregroundStyle(.secondary)
                                            .padding(.horizontal, 9).padding(.vertical, 4)
                                            .background(.primary.opacity(0.04), in: Capsule())
                                    }.buttonStyle(.plain).accessibilityHint("筛选此诗集")
                                }
                            }
                        }
                        Divider().frame(width: 36).padding(.vertical, 8)
                        PoetryText(text: store.fullText ?? "全文暂未收录。\n\(store.poem.lines.joined(separator: "，"))", highlight: store.highlightEndings, accent: store.accent)
                            .font(store.poetryFont.font(size: store.fontSize)).lineSpacing(14)
                            .multilineTextAlignment(.center).textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity).padding(.horizontal, 28).padding(.vertical, 42)
                }
                Divider()
                HStack(spacing: 18) {
                    Button("上一首", systemImage: "chevron.left") { store.previous(); copied = false }
                        .disabled(store.history.isEmpty)
                    Button("换一笺", systemImage: "chevron.right") { store.next(in: poems); copied = false }
                        .disabled(poems.isEmpty)
                    Spacer()
                    Button(store.isFavorite ? "已收藏" : "收藏", systemImage: store.isFavorite ? "heart.fill" : "heart") { store.toggleFavorite() }
                    Button(copied ? "已复制" : "复制诗词", systemImage: "doc.on.doc") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(store.copyText, forType: .string)
                        copied = true
                    }
                }.buttonStyle(.borderless).padding(18)
                Link("上网搜索这篇作品", destination: store.poem.searchURL)
                    .font(.system(size: 12)).padding(.bottom, 18)
            }.background(.ultraThinMaterial)
        }
        .frame(minWidth: 680, minHeight: 460)
        .toolbar {
            Button("画库", systemImage: "photo.on.rectangle") { openWindow(id: "paintings") }
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("篇名、作者或全文", text: $query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
            }
            .padding(.horizontal, 10).frame(width: 260, height: 28)
            .background(.primary.opacity(0.04), in: Capsule())
            .overlay(Capsule().stroke(.primary.opacity(0.08)))
        }
        .onChange(of: store.poem.id) { _, _ in copied = false }
        .onChange(of: store.searchRequest) { _, _ in searchFocused = true }
    }
}

private struct ReadingCommands: Commands {
    @ObservedObject var store: ReadingStore

    var body: some Commands {
        CommandGroup(replacing: .undoRedo) { }
        CommandGroup(replacing: .pasteboard) {
            Button("复制当前诗词") { copyCurrentPoem() }
                .keyboardShortcut("c", modifiers: .command)
            Button("粘贴") { NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil) }
                .keyboardShortcut("v", modifiers: .command)
            Button("全选") { NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil) }
                .keyboardShortcut("a", modifiers: .command)
        }
        CommandGroup(replacing: .textEditing) {
            Button("搜索诗词") { store.requestSearch() }
                .keyboardShortcut("f", modifiers: .command)
        }
        CommandGroup(replacing: .textFormatting) { }
        CommandMenu("阅读") {
            Button("上一首") { store.previous() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(store.history.isEmpty)
            Button("换一笺") { store.next() }
                .keyboardShortcut("]", modifiers: .command)
            Divider()
            Button(store.isFavorite ? "取消收藏" : "收藏当前诗词") { store.toggleFavorite() }
                .keyboardShortcut("d", modifiers: .command)
            Button("上网搜索当前作品") { NSWorkspace.shared.open(store.poem.searchURL) }
                .keyboardShortcut("f", modifiers: [.command, .shift])
        }
    }

    private func copyCurrentPoem() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(store.copyText, forType: .string)
    }
}

struct FavoriteDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data = Data()) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw FavoriteBackupError.invalid }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
struct ReadingSettings: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var store: ReadingStore
    @ViewState private var exporting = false
    @ViewState private var importing = false
    @ViewState private var document = FavoriteDocument()
    @ViewState private var notice = ""
    @ViewState private var showNotice = false
    private func report(_ message: String) { notice = message; showNotice = true }
    private var appearance: Binding<AppAppearance> {
        Binding(
            get: { store.appearance },
            set: { value in
                value.apply()
                store.appearance = value
            }
        )
    }
    var body: some View {
        Form {
            Section("外观") {
                Picker("App 外观", selection: appearance) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Text(appearance.name).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
                Text("控制一笺 App、设置和画库窗口；桌面小组件仍按各自样式显示。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("画库") {
                Button("管理画作与导入图片", systemImage: "photo.on.rectangle") { openWindow(id: "paintings") }
            }
            Section("阅读") {
                Picker("换诗方式", selection: $store.randomOrder) {
                    Text("随机 · 避开最近读过的诗").tag(true)
                    Text("按诗库顺序").tag(false)
                }
                Text("上一首返回实际阅读记录，保留最近 5 首，退出后也能继续。")
                    .font(.caption).foregroundStyle(.secondary)
                Picker("诗词字体", selection: $store.poetryFont) {
                    ForEach(PoetryFont.allCases, id: \.self) { font in Text(font.name).tag(font) }
                }
                Toggle("句末点色", isOn: $store.highlightEndings)
                if store.highlightEndings {
                    Picker("句末颜色", selection: $store.accent) {
                        ForEach(PoetryAccent.allCases, id: \.self) { color in Text(color.name).tag(color) }
                    }
                }
                Text("每半句最后一个汉字点色，标点与正文注记保持原样；这不是押韵标注。")
                    .font(.caption).foregroundStyle(.secondary)
                Slider(value: $store.fontSize, in: 17...30, step: 1) {
                    Text("正文字号 · \(Int(store.fontSize))")
                }
                Toggle("显示阅读页印章", isOn: $store.showSeal)
            }
            Section("诗集") {
                Toggle("显示诗集标签和筛选", isOn: $store.showCollections)
                if store.showCollections {
                    Picker("当前诗集", selection: $store.collection) {
                        Text("全部诗集").tag("")
                        ForEach(store.collections, id: \.self) { name in Text(name).tag(name) }
                    }
                }
                Text("仅保留原数据中可确认的诗集归属。作者可在搜索栏输入，无标签的诗仍保留在全部诗词中。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("收藏备份") {
                HStack {
                    Button("导出收藏…") {
                        do { document = FavoriteDocument(data: try store.exportFavorites()); exporting = true }
                        catch { report(error.localizedDescription) }
                    }
                    Button("导入收藏…") { importing = true }
                }
                Text("导入会合并收藏，不覆盖现有收藏。备份只包含诗名、作者和诗词标识。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("桌面小组件") {
                Text("右键诗笺 → 编辑小组件，可设置轮换频率、换诗方式、字体、句末点色、印章、详情入口及国画模式。国画只在大尺寸小组件生效，上半部画、下半部诗，默认关闭。各卡片单独设置，App 内的配色不会同步改变桌面卡片。")
                    .foregroundStyle(.secondary)
                Text("同色诗笺需使用不同的“独立卡片”编号：逐张打开“编辑小组件”，依次选择第一笺、第二笺等。白色与墨色可分别从第一笺开始。")
                    .font(.caption).foregroundStyle(.secondary)
                Link("国画来源 · 大都会博物馆开放资源", destination: URL(string: "https://www.metmuseum.org/hubs/open-access")!)
                    .font(.caption)
            }
        }
        .formStyle(.grouped).padding(16).frame(width: 450, height: 560)
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "一笺收藏") { result in
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError { report(error.localizedDescription) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let granted = url.startAccessingSecurityScopedResource()
                defer { if granted { url.stopAccessingSecurityScopedResource() } }
                let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
                if (attributes[.size] as? NSNumber)?.intValue ?? 0 > 2_000_000 { throw FavoriteBackupError.tooLarge }
                let summary = try store.importFavorites(Data(contentsOf: url))
                report("新增 \(summary.added) 首，已有 \(summary.existing) 首，未匹配 \(summary.unknown) 条。")
            } catch { if (error as NSError).code != NSUserCancelledError { report(error.localizedDescription) } }
        }
        .alert("收藏备份", isPresented: $showNotice) { Button("好", role: .cancel) {} } message: { Text(notice) }

    }
}
