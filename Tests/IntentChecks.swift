import Foundation
@main struct IntentChecks {
    static func main() async throws {
        let firstInstance = PoetryConfiguration()
        let secondInstance = PoetryConfiguration()
        firstInstance.cardSlot = .one
        secondInstance.cardSlot = .two
        let legacyInstance = PoetryConfiguration()
        legacyInstance.cardSlot = nil
        precondition(legacyInstance.resolvedCardSlot == .one)
        defer {
            UserDefaults.standard.removeObject(forKey: "selection.v3.glass.one")
            UserDefaults.standard.removeObject(forKey: "selection.v3.glass.two")
        }
        let firstEntries = PoetryProvider(ink: false).entries(starting: Date(timeIntervalSince1970: 12_345), configuration: firstInstance)
        let secondEntries = PoetryProvider(ink: false).entries(starting: Date(timeIntervalSince1970: 12_345), configuration: secondInstance)
        precondition(firstEntries.first?.key != secondEntries.first?.key)
        precondition(firstEntries.first?.poem != secondEntries.first?.poem)

        let fontOptions = try await WidgetFontOptions().results()
        let accentOptions = try await WidgetAccentOptions().results()
        precondition(fontOptions == PoetryFont.allCases.map(\.name))
        precondition(accentOptions == PoetryAccent.allCases.map(\.name))
        for accent in PoetryAccent.allCases {
            let configuration = PoetryConfiguration()
            configuration.endingColor = accent.name
            configuration.highlightEndings = true
            precondition(configuration.accent == accent && configuration.highlightEndings)
        }
        for font in PoetryFont.allCases {
            let configuration = PoetryConfiguration()
            configuration.fontChoice = font.name
            precondition(configuration.poetryFont == font)
        }
        // These are the actual archived values observed from existing desktop cards.
        for (index, font) in PoetryFont.allCases.enumerated() {
            let configuration = PoetryConfiguration()
            configuration.fontChoice = String(index)
            configuration.endingColor = String(index)
            let entries = PoetryProvider(ink: true).entries(starting: .now, configuration: configuration)
            precondition(entries.allSatisfy { $0.poetryFont == font && $0.accent == PoetryAccent.allCases[index] })
        }
        for frequency in RotationFrequency.allCases { precondition(RotationFrequency.caseDisplayRepresentations[frequency] != nil) }
        for ink in [false, true] {
            for font in PoetryFont.allCases {
                for accent in PoetryAccent.allCases {
                    let configuration = PoetryConfiguration()
                    configuration.fontChoice = font.name
                    configuration.endingColor = accent.name
                    configuration.highlightEndings = true
                    let entries = PoetryProvider(ink: ink).entries(starting: Date(timeIntervalSince1970: 12345), configuration: configuration)
                    precondition(entries.count == 9)
                    precondition(entries.allSatisfy { $0.poetryFont == font && $0.accent == accent && $0.highlightEndings })
                }
            }
        }
        precondition(WidgetCardSlot.caseDisplayRepresentations.count == 12)
        var usedSlots = Set<WidgetCardSlot>()
        let allocated = (0..<6).map { _ -> WidgetCardSlot in
            let slot = WidgetCardSlot.firstAvailable(excluding: usedSlots)
            usedSlots.insert(slot)
            return slot
        }
        precondition(allocated == [.one, .two, .three, .four, .five, .six])
        usedSlots.remove(.three)
        precondition(WidgetCardSlot.firstAvailable(excluding: usedSlots) == .three)
        print("PASS: independent widget slots, string option providers and 18 timeline combinations; does NOT verify OS configuration archive decoding")
        let paintings = (0..<50).map { PaintingArtwork(objectID: $0, title: "test", artistDisplayName: "test", file: "test.jpg", objectURL: "https://example.invalid") }
        let anchor = Date(timeIntervalSince1970: 123456)
        let cycle = (0..<50).map { PaintingLibrary.artwork(at: anchor.addingTimeInterval(Double($0) * 3600), interval: 3600, anchor: anchor, startIndex: 17, items: paintings)!.objectID }
        precondition(Set(cycle).count == 50)
        precondition(PaintingLibrary.artwork(at: anchor, interval: 3600, anchor: anchor, startIndex: 17, items: paintings)?.objectID == cycle[0])
        precondition(PaintingLibrary.artwork(at: anchor.addingTimeInterval(3599), interval: 3600, anchor: anchor, startIndex: 17, items: paintings)?.objectID == cycle[0])
        precondition(PaintingLibrary.artwork(at: anchor.addingTimeInterval(50 * 3600), interval: 3600, anchor: anchor, startIndex: 17, items: paintings)?.objectID == cycle[0])
        precondition(PaintingLibrary.artwork(at: anchor, interval: 3600, anchor: anchor, startIndex: 17, items: []) == nil)
        precondition(!PoetryConfiguration().showPainting)
        print("PASS: 50-artwork stable shuffle, boundaries, full cycle and disabled default")
        let key = "verification.selection"
        defer { UserDefaults.standard.removeObject(forKey: key) }
        precondition(NextPoemIntent.openAppWhenRun == false)
        let before = Date()
        _ = try await NextPoemIntent(key: key, nextIndex: Poetry.poems.count - 1).perform()
        let first = Selection.load(key: key)
        precondition(first.index == Poetry.poems.count - 1 && first.anchor >= before)
        _ = try await NextPoemIntent(key: key, nextIndex: 0).perform()
        let second = Selection.load(key: key)
        precondition(second.index == 0 && second.anchor >= first.anchor)
        precondition(Poetry.poem(at: second.anchor, interval: 3600, anchor: second.anchor, startIndex: second.index) == Poetry.poems[0])
        precondition(Poetry.poem(at: second.anchor.addingTimeInterval(3600), interval: 3600, anchor: second.anchor, startIndex: second.index) == Poetry.poems[1])
        print("PASS: AppIntent executes without opening host; selection persists; last-to-first wrap; next automatic interval advances")
    }
}
