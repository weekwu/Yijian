import Foundation

@main
struct RotationChecks {
    static func main() {
        precondition(Poetry.poems.count == Set(Poetry.poems.map(\.id)).count)
        for slot in -10...30 {
            let boundary = Date(timeIntervalSince1970: Double(slot) * Poetry.interval)
            let dates = Poetry.dates(starting: boundary.addingTimeInterval(-1))
            precondition(dates.count == 9)
            precondition(dates[1] == boundary)
            precondition(zip(dates, dates.dropFirst()).allSatisfy { $0 < $1 })
            precondition(Poetry.poem(at: boundary) != Poetry.poem(at: boundary.addingTimeInterval(-1)))
            precondition(Poetry.poem(at: boundary) == Poetry.poem(at: boundary.addingTimeInterval(Poetry.interval * Double(Poetry.poems.count))))
            precondition(Poetry.nextBoundary(after: boundary) == boundary.addingTimeInterval(Poetry.interval))
        }
        precondition(Poetry.poems.allSatisfy { $0.lines.count == 2 && !$0.author.isEmpty && !$0.dynasty.isEmpty })
        for interval: TimeInterval in [30, 3600, 10800, 21600, 86400] {
            let anchor = Date(timeIntervalSince1970: 12345)
            for index in Poetry.poems.indices {
                precondition(Poetry.poem(at: anchor, interval: interval, anchor: anchor, startIndex: index) == Poetry.poems[index])
                precondition(Poetry.poem(at: anchor.addingTimeInterval(interval), interval: interval, anchor: anchor, startIndex: index) == Poetry.poems[(index + 1) % Poetry.poems.count])
                let dates = Poetry.dates(starting: anchor.addingTimeInterval(1), interval: interval, anchor: anchor)
                precondition(dates[1] == anchor.addingTimeInterval(interval))
                precondition(zip(dates, dates.dropFirst()).allSatisfy { $0 < $1 })
            }
        }
        for poem in Poetry.poems {
            let url = poem.searchURL
            precondition(url.scheme == "https" && url.host == "www.bing.com")
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            precondition(query.count == 1 && query[0].name == "q")
            precondition(query[0].value == "\(poem.title) \(poem.author) \(poem.lines.joined(separator: "，"))")
        }
        let unusual = Poem(id: "test-url", lines: ["甲&乙", "问?号#%"], author: "作者", dynasty: "唐", title: "题名 + 空格")
        precondition(URLComponents(url: unusual.searchURL, resolvingAgainstBaseURL: false)!.queryItems!.count == 1)
        print("PASS: 41 boundaries; \(Poetry.poems.count * 5) anchor/frequency cases; \(Poetry.poems.count) search URLs; reserved-character encoding; poem data")
    }
}
