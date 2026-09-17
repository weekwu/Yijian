import SwiftUI
import AppKit
import WidgetKit

struct PaintingArtwork: Codable, Identifiable {
    let objectID: Int
    let title: String
    let artistDisplayName: String
    var file: String
    let objectURL: String
    var variantID: String? = nil
    var originalFile: String? = nil
    var cropNormalized: [Double]? = nil
    var preserveFull: Bool? = nil
    var id: String { variantID ?? file }
}

enum PaintingLibrary {
    static let defaults: [PaintingArtwork] = {
        guard let url = Bundle.main.url(forResource: "manifest", withExtension: "json", subdirectory: "Paintings"),
              let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([PaintingArtwork].self, from: data) else { return [] }
        return items
    }()
    static var artworks: [PaintingArtwork] {
        let state = PersonalPaintings.read()
        return (defaults.map { state.replacements[$0.id] ?? $0 } + state.imports).filter { !state.disabled.contains($0.id) }
    }
    // Each selection starts a stable shuffled cycle: no adjacent repeat, no background timer.
    static func artwork(at date: Date, interval: TimeInterval, anchor: Date, startIndex: Int, items: [PaintingArtwork] = artworks) -> PaintingArtwork? {
        guard !items.isEmpty else { return nil }
        var order = Array(items.indices)
        var seed = anchor.timeIntervalSince1970.bitPattern ^ UInt64(startIndex) ^ 0xD1B54A32D192ED03
        if order.count > 1 {
            for i in stride(from: order.count - 1, through: 1, by: -1) {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                order.swapAt(i, Int(seed % UInt64(i + 1)))
            }
        }
        let slot = Int(floor(date.timeIntervalSince(anchor) / interval))
        return items[order[(slot % order.count + order.count) % order.count]]
    }
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 2
        cache.totalCostLimit = 4 * 1024 * 1024
        return cache
    }()
    static func image(for artwork: PaintingArtwork) -> NSImage? {
        if let image = cache.object(forKey: artwork.file as NSString) { return image }
        guard let url = fileURL(for: artwork),
              let image = NSImage(contentsOf: url) else { return nil }
        cache.setObject(image, forKey: artwork.file as NSString, cost: 960 * 480 * 4)
        return image
    }
    static func fileURL(for artwork: PaintingArtwork) -> URL? {
        guard PersonalPaintings.validFile(artwork.file) else { return nil }
        let personal = PersonalPaintings.root?.appendingPathComponent(artwork.file)
        return personal.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil } ?? Bundle.main.url(forResource: artwork.file, withExtension: nil, subdirectory: "Paintings")
    }

}

// A separate image region keeps every poem off the painting, including in dark mode.
struct PaintingPoemCard: View {
    let poem: Poem
    let artwork: PaintingArtwork
    var ink = false
    var showSeal = false
    var showSearch = true
    var poetryFont: PoetryFont = .songti
    var highlightEndings = false
    var accent: PoetryAccent = .vermilion
    private var secondary: Color { ink ? .white.opacity(0.65) : .secondary }
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                artworkImage
                    .frame(width: max(0, geometry.size.width - 24), height: max(0, geometry.size.height * 0.48 - 12))
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityLabel("国画局部：\(artwork.title)，\(artwork.artistDisplayName)，大都会博物馆")
                HStack(spacing: 6) {
                    if showSeal { PoetrySeal().frame(width: 14, height: 16) }
                    Text("一笺").font(.system(size: 10, weight: .medium)).tracking(3)
                    Spacer()
                    if showSearch { Color.clear.frame(width: 24, height: 24) }
                }
                .foregroundStyle(secondary)
                .padding(.horizontal, 10).padding(.top, 8)
                Spacer(minLength: 8)
                VStack(spacing: 9) {
                    ForEach(poem.lines, id: \.self) { line in
                        PoetryText(text: line, highlight: highlightEndings, accent: accent, ink: ink, nativeRuns: true)
                            .font(poetryFont.font(size: 20)).tracking(1.5)
                            .lineLimit(1).minimumScaleFactor(0.65)
                    }
                }
                .foregroundStyle(ink ? Color.white.opacity(0.94) : Color.primary)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 14)
                Spacer(minLength: 12)
                VStack(spacing: 4) {
                    Text("\(poem.dynasty) · \(poem.author)").font(.system(size: 10, weight: .medium)).tracking(1)
                    Text("《\(poem.title)》").font(.system(size: 9)).lineLimit(1)
                }
                .foregroundStyle(secondary)
                .padding(.horizontal, 12).padding(.bottom, 6)
            }
            .padding(12)
        }
    }
    @ViewBuilder private var artworkImage: some View {
        if let image = PaintingLibrary.image(for: artwork) {
            let nativeImage = Image(nsImage: image).resizable()
            if #available(macOS 15.0, *) {
                nativeImage.widgetAccentedRenderingMode(.fullColor).aspectRatio(2, contentMode: .fill)
            } else { nativeImage.aspectRatio(2, contentMode: .fill) }
        } else {
            Rectangle().fill(secondary.opacity(0.08))
        }
    }
}
