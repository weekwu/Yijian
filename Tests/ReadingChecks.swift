import Foundation
@main struct ReadingChecks {
 static func main() throws {
  let defaults = UserDefaults(suiteName: "ReadingChecks")!
  defaults.removePersistentDomain(forName: "ReadingChecks")
  defer { defaults.removePersistentDomain(forName: "ReadingChecks") }
  let texts = try JSONDecoder().decode([String:String].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "outputs/Yijian/App/FullPoems.json")))
  for poem in Poetry.poems {
   precondition(Poem.fromDetailURL(poem.detailURL) == poem)
   precondition(!(texts[poem.id] ?? "").isEmpty)
  }
  let store = ReadingStore(defaults: defaults, fullPoems: texts)
  precondition(store.appearance == .system)
  store.appearance = .dark
  precondition(ReadingStore(defaults: defaults, fullPoems: texts).appearance == .dark)
  let initial = store.poem
  store.open(Poetry.poems[12].detailURL)
  precondition(store.poem == Poetry.poems[12])
  store.toggleFavorite()
  let restored = ReadingStore(defaults: defaults, fullPoems: texts)
  precondition(restored.isFavorite && restored.poem == store.poem)
  store.previous(); precondition(store.poem == initial && store.history.isEmpty)
  store.previous(); precondition(store.poem == initial)
  store.open(URL(string: "yijian://poem/unknown")!); precondition(store.poem == initial)
  precondition(Poem.fromDetailURL(URL(string: "https://poem/wangwei-deer")!) == nil)
  store.next(); precondition(store.history.count == 1)
  precondition(store.copyText.contains(store.fullText!))
  precondition(store.randomOrder)
  for _ in 0..<20 {
    let recent = Set(store.history + [store.poem.id])
    store.next()
    precondition(!recent.contains(store.poem.id) && store.history.count <= 5)
  }
  let trail = store.history
  let persisted = ReadingStore(defaults: defaults, fullPoems: texts)
  precondition(persisted.history == trail)
  for id in trail.reversed() { store.previous(); precondition(store.poem.id == id) }
  store.randomOrder = false
  let previousIndex = Poetry.poems.firstIndex(of: store.poem)!
  store.next(); precondition(store.poem == Poetry.poems[(previousIndex + 1) % Poetry.poems.count])
  store.fontSize = 25; store.showSeal = false
  let settings = ReadingStore(defaults: defaults, fullPoems: texts)
  precondition(!settings.randomOrder && settings.fontSize == 25 && !settings.showSeal)
  let anchor = Date(timeIntervalSince1970: 12345)
  let shuffled = (0..<Poetry.poems.count).map {
    Poetry.randomPoem(at: anchor.addingTimeInterval(Double($0)*3600), interval: 3600, anchor: anchor, startIndex: 7).id
  }
  precondition(shuffled.first == Poetry.poems[7].id && Set(shuffled).count == Poetry.poems.count)
  precondition(Poetry.randomPoem(at: anchor.addingTimeInterval(3600), interval: 3600, anchor: anchor, startIndex: 7).id == shuffled[1])
  let collectionsURL = URL(fileURLWithPath: CommandLine.arguments.dropFirst().dropFirst().first ?? "outputs/Yijian/App/PoemCollections.json")
  let tags = try JSONDecoder().decode([String:[String]].self, from: Data(contentsOf: collectionsURL))
  let filtered = ReadingStore(defaults: defaults, fullPoems: texts, collections: tags)
  filtered.collection = "唐诗三百首"
  let tang = filtered.poems()
  precondition(tang.count == 300 && tang.allSatisfy { tags[$0.id]?.contains("唐诗三百首") == true })
  let author = filtered.poems(matching: "王维")
  precondition(!author.isEmpty && author.allSatisfy { $0.author == "王维" })
  filtered.select(tang[0])
  for _ in 0..<12 { filtered.next(); precondition(tang.contains(filtered.poem)) }
  filtered.randomOrder = false
  filtered.select(tang.last!); filtered.next(); precondition(filtered.poem == tang[0])
  let saved = ReadingStore(defaults: defaults, fullPoems: texts, collections: tags)
  precondition(saved.collection == "唐诗三百首")
  filtered.showCollections = false
  precondition(filtered.collection.isEmpty && filtered.poems().count == Poetry.poems.count)
  let untagged = Poetry.poems.first { tags[$0.id] == nil }!
  precondition(filtered.collections(for: untagged).isEmpty && filtered.poems().contains(untagged))
  filtered.showCollections = true
  filtered.collection = "千家诗"
  let small = Array(filtered.poems().prefix(2))
  filtered.select(small[0]); filtered.randomOrder = true
  for _ in 0..<8 { let prior = filtered.poem; filtered.next(in: small); precondition(filtered.poem != prior && small.contains(filtered.poem)) }
  let beforeEmpty = filtered.poem; filtered.next(in: []); precondition(filtered.poem == beforeEmpty)
  for poem in Poetry.poems { for line in poem.lines {
    precondition(PoetryEndings.offsets(in: line) == Set([line.count - 1]))
  } }
  let annotated = "孤帆远影碧空尽，唯见长江天际流。 (唯 通：惟)"
  let accents = PoetryEndings.offsets(in: annotated)
  precondition(accents == Set([6,14]))
  precondition(PoetryEndings.offsets(in: "山（注记）") == Set([0]))
  precondition(PoetryEndings.offsets(in: "，。（注记）").isEmpty)
  precondition(PoetryEndings.offsets(in: "山，水。\n月！风？") == Set([0,2,5,7]))
  filtered.poetryFont = .hiragino; filtered.highlightEndings = true; filtered.accent = .rose
  let typography = ReadingStore(defaults: defaults, fullPoems: texts, collections: tags)
  precondition(typography.poetryFont == .hiragino && typography.highlightEndings && typography.accent == .rose)
  let backupStore = ReadingStore(defaults: defaults, fullPoems: texts, collections: tags)
  backupStore.collection = ""
  backupStore.select(Poetry.poems[0]); if !backupStore.isFavorite { backupStore.toggleFavorite() }
  let backup = try backupStore.exportFavorites()
  let secondDefaults = UserDefaults(suiteName: "ReadingBackupChecks")!
  secondDefaults.removePersistentDomain(forName: "ReadingBackupChecks")
  defer { secondDefaults.removePersistentDomain(forName: "ReadingBackupChecks") }
  let destination = ReadingStore(defaults: secondDefaults, fullPoems: texts, collections: tags)
  let merged = try destination.importFavorites(backup)
  precondition(merged.added == backupStore.favorites.count && destination.favorites == backupStore.favorites)
  let duplicate = try destination.importFavorites(backup)
  precondition(duplicate.added == 0 && duplicate.existing == destination.favorites.count)
  let unchanged = destination.favorites
  for invalid in [Data("{}".utf8), Data("{\"version\":2,\"poems\":[]}".utf8), Data(repeating: 0, count: 2_000_001)] {
    do { _ = try destination.importFavorites(invalid); preconditionFailure("Invalid backup accepted") } catch {}
    precondition(destination.favorites == unchanged)
  }
  let unknown = try destination.importFavorites(Data("{\"version\":1,\"poems\":[{\"id\":\"missing\",\"title\":\"missing\",\"author\":\"missing\"}]}".utf8))
  precondition(unknown.unknown == 1 && destination.favorites == unchanged)
  precondition(destination.poems(matching: "空山不见人").contains(Poetry.poems[0]))
  precondition(!Poetry.poems[0].lines.joined().contains("空山不见人"))
  print("PASS: full-text-only query; backup round trip; merge and deduplication; invalid/version/size rejection; unknown record preservation")
  print("PASS: 2000 clause endings; punctuation and notes preserved; typography settings persist")
  print("PASS: source collections; combined author filter; scoped random and ordered navigation; small/empty pools; hidden filter reset; untagged inclusion")
  print("PASS: random avoids recent five; persisted history, appearance and settings; ordered navigation; stable unique widget shuffle")
  print("PASS: all detail links and full texts; persisted favorites; reading history; invalid routes; complete copy text")
 }
}
