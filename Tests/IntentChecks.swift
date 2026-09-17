import Foundation
@main struct IntentChecks {
    static func main() async throws {
        for accent in PoetryAccent.allCases {
            precondition(PoetryAccent.caseDisplayRepresentations[accent] != nil)
            let configuration = PoetryConfiguration()
            configuration.accent = accent
            configuration.highlightEndings = true
            precondition(configuration.accent == accent && configuration.highlightEndings)
        }
        for font in PoetryFont.allCases { precondition(PoetryFont.caseDisplayRepresentations[font] != nil) }
        for frequency in RotationFrequency.allCases { precondition(RotationFrequency.caseDisplayRepresentations[frequency] != nil) }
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
