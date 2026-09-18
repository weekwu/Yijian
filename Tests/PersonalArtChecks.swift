import Foundation
import AppKit
import ImageIO
@main struct PersonalArtChecks {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let a = PaintingArtwork(objectID: 1,title: "fixture",artistDisplayName: "test",file: "a.jpg",objectURL: "",variantID: "default-1",originalFile: "original.jpg",cropNormalized: [0,0,1,0.25],preserveFull: false)
        var state = PersonalPaintings.State();state.disabled.insert(a.id);state.replacements[a.id] = a;state.imports = [PaintingArtwork(objectID: 0,title: "personal",artistDisplayName: "test",file: "b.jpg",objectURL: "",variantID: "personal-1")]
        try PersonalPaintings.write(state,at: root)
        let loaded = PersonalPaintings.read(at: root)
        precondition(loaded.disabled == state.disabled && loaded.replacements[a.id]?.originalFile == "original.jpg" && loaded.imports.count == 1)
        precondition(!PersonalPaintings.validFile("../a.jpg") && !PersonalPaintings.validFile("dir/a.jpg") && PersonalPaintings.validFile("a.jpg"))
        guard let ctx = CGContext(data: nil,width: 1200,height: 2400,bitsPerComponent: 8,bytesPerRow: 0,space: CGColorSpace(name: CGColorSpace.sRGB)!,bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fatalError() }
        ctx.setFillColor(CGColor(red: 0.3,green: 0.6,blue: 0.2,alpha: 1));ctx.fill(CGRect(x: 0,y: 0,width: 1200,height: 2400))
        let image = ctx.makeImage()!, c = ArtProcessing.initial(image)
        precondition(abs(c[2]*1200/(c[3]*2400)-2)<0.001)
        for full in [false,true] {
            let data = try ArtProcessing.jpeg(image,crop: c,full: full)
            let source = CGImageSourceCreateWithData(data as CFData,nil)!, result = CGImageSourceCreateImageAtIndex(source,0,nil)!
            precondition(result.width == 960 && result.height == 480)
        }
        do { _ = try ArtProcessing.jpeg(image,crop: [0.9,0,1,1],full: false);fatalError("invalid crop accepted") } catch { }
        let anchor = Date(timeIntervalSince1970: 1_700_000_000)
        let artworks = [a] + loaded.imports
        let cycle = (0..<12).compactMap {
            PaintingLibrary.artwork(at: anchor.addingTimeInterval(Double($0) * 3600), interval: 3600, anchor: anchor, startIndex: 0, items: artworks)?.id
        }
        precondition(cycle.count == 12 && zip(cycle, cycle.dropFirst()).allSatisfy { $0 != $1 })
        precondition(PaintingLibrary.artwork(at: anchor, interval: 3600, anchor: anchor, startIndex: 0, items: []) == nil)
        precondition(PaintingLibrary.artwork(at: anchor, interval: 3600, anchor: anchor, startIndex: 0, items: [a])?.id == a.id)
        print("PASS: personal library persistence, disabled/restored data, source retention, paths, fixed-ratio crop, JPEG dimensions and invalid bounds")
    }
}
