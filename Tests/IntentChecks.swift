import Foundation
@main struct IntentChecks {
    static func main() async throws {
        for accent in WidgetAccentChoice.allCases {
            precondition(WidgetAccentChoice.caseDisplayRepresentations[accent] != nil)
            let configuration = PoetryConfiguration()
            configuration.endingColor = accent
            configuration.highlightEndings = true
            precondition(configuration.accent == accent.accent && configuration.highlightEndings)
        }
        for font in WidgetFontChoice.allCases {
            precondition(WidgetFontChoice.caseDisplayRepresentations[font] != nil)
            let configuration = PoetryConfiguration()
            configuration.fontChoice = font
            precondition(configuration.poetryFont == font.font)
        }
        for frequency in RotationFrequency.allCases { precondition(RotationFrequency.caseDisplayRepresentations[frequency] != nil) }
        for ink in [false, true] {
            for font in WidgetFontChoice.allCases {
                for accent in WidgetAccentChoice.allCases {
                    let configuration = PoetryConfiguration()
                    configuration.fontChoice = font
                    configuration.endingColor = accent
                    configuration.highlightEndings = true
                    let entries = PoetryProvider(ink: ink).entries(starting: Date(timeIntervalSince1970: 12345), configuration: configuration)
                    precondition(entries.count == 9)
                    precondition(entries.allSatisfy { $0.poetryFont == font.font && $0.accent == accent.accent && $0.highlightEndings })
                }
            }
        }
        print("PASS: 18 appearance combinations survive all 9 actual provider timeline entries")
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
