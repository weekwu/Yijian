import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers
import WidgetKit

private typealias ArtState<Value> = SwiftUI.State<Value>

private func artError(_ message: String) -> NSError { NSError(domain: "Yijian.Art", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }

enum ArtProcessing {
    static func decode(_ url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int,
              w > 0, h > 0, Double(w) * Double(h) <= 100_000_000 else { throw artError("无法读取图片，或图片超过一亿像素。") }
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 12000] as CFDictionary) else { throw artError("图片格式无法读取。") }
        return image
    }
    static func initial(_ image: CGImage) -> [Double] {
        let w = min(0.88, 1.76 * Double(image.height) / Double(image.width))
        let h = w * Double(image.width) / (2 * Double(image.height))
        return [(1-w)/2, (1-h)/2, w, h]
    }
    static func jpeg(_ image: CGImage, crop: [Double], full: Bool) throws -> Data {
        guard crop.count == 4, crop.allSatisfy({ $0.isFinite }), crop[0] >= 0, crop[1] >= 0, crop[2] > 0, crop[3] > 0, crop[0]+crop[2] <= 1.000001, crop[1]+crop[3] <= 1.000001 else { throw artError("选框超出图片。") }
        let rect = full ? CGRect(x: 0,y: 0,width: image.width,height: image.height) : CGRect(x: crop[0]*Double(image.width),y: crop[1]*Double(image.height),width: crop[2]*Double(image.width),height: crop[3]*Double(image.height)).integral
        if !full && abs(rect.width / rect.height - 2) > 0.02 { throw artError("选框必须保持 2:1。") }
        guard let cut = image.cropping(to: rect), let context = CGContext(data: nil,width: 960,height: 480,bitsPerComponent: 8,bytesPerRow: 0,space: CGColorSpace(name: CGColorSpace.sRGB)!,bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw artError("裁剪失败。") }
        context.setFillColor(CGColor(red: 0.97,green: 0.95,blue: 0.92,alpha: 1));context.fill(CGRect(x: 0,y: 0,width: 960,height: 480));context.interpolationQuality = .high
        let scale = min(960/rect.width,480/rect.height), w = full ? rect.width*scale : 960, h = full ? rect.height*scale : 480
        context.draw(cut,in: CGRect(x: (960-w)/2,y: (480-h)/2,width: w,height: h))
        let data = NSMutableData()
        guard let result = context.makeImage(), let dest = CGImageDestinationCreateWithData(data,"public.jpeg" as CFString,1,nil) else { throw artError("无法生成成品。") }
        CGImageDestinationAddImage(dest,result,[kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw artError("无法保存成品。") }
        return data as Data
    }
}

@MainActor final class ArtLibraryStore: ObservableObject {
    @Published var state = PersonalPaintings.read()
    @Published var selection: String?
    @Published var message = ""
    @Published var busy = false
    var items: [PaintingArtwork] { PaintingLibrary.defaults.map { state.replacements[$0.id] ?? $0 } + state.imports }
    var selected: PaintingArtwork? { items.first { $0.id == selection } }
    init() { selection = items.first?.id }
    func originalURL(_ art: PaintingArtwork) -> URL? {
        guard let file = art.originalFile, PersonalPaintings.validFile(file) else { return nil }
        if let root = PersonalPaintings.root { let url = root.appendingPathComponent("Originals").appendingPathComponent(file);if FileManager.default.fileExists(atPath: url.path) { return url } }
        return Bundle.main.url(forResource: file,withExtension: nil,subdirectory: "ArtOriginals")
    }
    func commit(_ next: PersonalPaintings.State) throws {
        guard let root = PersonalPaintings.root else { throw artError("画库共享目录不可用，修改尚未保存。") }
        try PersonalPaintings.write(next,at: root);state = next;WidgetCenter.shared.reloadAllTimelines()
    }
    func toggle(_ art: PaintingArtwork) {
        do { var next = state;if next.disabled.contains(art.id) { next.disabled.remove(art.id) } else { next.disabled.insert(art.id) };try commit(next);message = "已更新轮换画库" } catch { message = error.localizedDescription }
    }
    func restore(_ art: PaintingArtwork) {
        do { var next = state;next.replacements.removeValue(forKey: art.id);next.disabled.remove(art.id);try commit(next);message = "已恢复默认构图" } catch { message = error.localizedDescription }
    }
    func removePersonal(_ art: PaintingArtwork) {
        do {
            var next = state
            guard let i = next.imports.firstIndex(where: { $0.id == art.id }) else { return }
            let removed = next.imports.remove(at: i);next.removedImports = (next.removedImports ?? [])+[removed]
            try commit(next);selection = items.first?.id;message = "已移除个人构图，可恢复；原图保留。"
        } catch { message = error.localizedDescription }
    }
    func undoRemove() {
        do {
            var next = state
            guard let art = next.removedImports?.popLast() else { return }
            next.imports.append(art);try commit(next);selection = art.id;message = "已恢复个人构图"
        } catch { message = error.localizedDescription }
    }
    func importPhoto() async {
        guard !busy else { return };busy = true;defer { busy = false }
        let panel = NSOpenPanel();panel.allowedContentTypes = [.jpeg, .png, .tiff, .heic, .gif, .image];panel.canChooseFiles = true;panel.canChooseDirectories = false;panel.allowsMultipleSelection = false;panel.prompt = "导入图片"
        let response = await withCheckedContinuation { continuation in panel.begin { result in continuation.resume(returning: result) } }
        guard response == .OK, let url = panel.url else { return }
        let accessed = url.startAccessingSecurityScopedResource();defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            guard let root = PersonalPaintings.root else { throw artError("画库共享目录不可用。") }
            // Reject oversized files before mapping or decoding them; recheck after reading.
            let limit = 50 * 1024 * 1024
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            guard let size, size <= limit else { throw artError("请选择小于 50 MB 的图片。") }
            let data = try await Task.detached { try Data(contentsOf: url, options: .mappedIfSafe) }.value
            guard data.count <= limit else { throw artError("请选择小于 50 MB 的图片。") }
            let image = try await Task.detached { try ArtProcessing.decode(url) }.value;let id = "personal-"+UUID().uuidString, original = id+"."+url.pathExtension
            let dir = root.appendingPathComponent("Originals");try FileManager.default.createDirectory(at: dir,withIntermediateDirectories: true);try data.write(to: dir.appendingPathComponent(original),options: .atomic)
            let crop = ArtProcessing.initial(image), file = id+".jpg";let jpeg = try await Task.detached { try ArtProcessing.jpeg(image,crop: crop,full: false) }.value;try jpeg.write(to: root.appendingPathComponent(file),options: .atomic)
            var next = state;next.imports.append(PaintingArtwork(objectID: 0,title: url.deletingPathExtension().lastPathComponent,artistDisplayName: "个人导入",file: file,objectURL: "",variantID: id,originalFile: original,cropNormalized: crop,preserveFull: false));try commit(next);selection = id;message = "已导入，调整构图后点击保存。图片仅保存在本机。"
        } catch { message = error.localizedDescription }
    }
    func save(_ art: PaintingArtwork, image: CGImage, crop: [Double], full: Bool, asNew: Bool) async {
        guard !busy else { return }
        guard let root = PersonalPaintings.root else { message = "共享目录不可用，未保存。";return }
        busy = true;defer { busy = false }
        do {
            let bytes = try await Task.detached(priority: .userInitiated) { try ArtProcessing.jpeg(image,crop: crop,full: full) }.value
            let file = "crop-"+UUID().uuidString+".jpg";try bytes.write(to: root.appendingPathComponent(file),options: .atomic)
            var changed = art;changed.file = file;changed.cropNormalized = crop;changed.preserveFull = full
            var next = state
            if asNew { changed.variantID = "personal-"+UUID().uuidString;next.imports.append(changed) }
            else if let i = next.imports.firstIndex(where: { $0.id == art.id }) { next.imports[i] = changed }
            else { next.replacements[art.id] = changed }
            try commit(next);selection = changed.id;message = asNew ? "已新增构图并加入轮换" : "已保存，小组件画库已更新"
        } catch { message = error.localizedDescription }
    }
}

struct ArtLibraryView: View {
    @StateObject private var store = ArtLibraryStore()
    var body: some View {
        NavigationSplitView {
            List(selection: $store.selection) {
                ForEach(store.items) { art in
                    HStack(spacing: 9) {
                        ArtThumbnail(art: art).frame(width: 68,height: 34).clipShape(RoundedRectangle(cornerRadius: 5))
                        VStack(alignment: .leading,spacing: 5) {
                            Text(art.title).lineLimit(2)
                            Text(store.state.disabled.contains(art.id) ? "已停用" : art.artistDisplayName).font(.caption).foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity,alignment: .leading).contentShape(Rectangle()).tag(art.id)
                }
            }.navigationSplitViewColumnWidth(min: 180,ideal: 220)
        } detail: {
            if let art = store.selected { ArtEditor(store: store,art: art).id(art.id+art.file) }
            else { ContentUnavailableView("选择一幅画",systemImage: "photo") }
        }
        .toolbar {
            Button("导入图片",systemImage: "plus") { Task { await store.importPhoto() } }.disabled(store.busy)
            if !(store.state.removedImports ?? []).isEmpty { Button("恢复最近移除",systemImage: "arrow.uturn.backward") { store.undoRemove() }.disabled(store.busy) }
        }
        .safeAreaInset(edge: .bottom) {
            HStack { Text(store.message.isEmpty ? "默认画可停用并恢复；个人图片仅保存在本机。" : store.message).font(.caption).foregroundStyle(.secondary);Spacer();Text("\(store.items.count) 个构图").font(.caption) }.padding(12).background(.bar)
        }
        .frame(minWidth: 800,minHeight: 650)
    }
}

struct ArtEditor: View {
    @ObservedObject var store: ArtLibraryStore
    let art: PaintingArtwork
    @ArtState private var original: CGImage?
    @ArtState private var cx = 0.5
    @ArtState private var cy = 0.5
    @ArtState private var width = 0.88
    @ArtState private var full = false
    @ArtState private var dragStart: CGPoint?
    @ArtState private var error = ""
    private var crop: [Double] {
        guard let original else { return [0,0,1,1] }
        let w = min(width,min(1,2*Double(original.height)/Double(original.width))),h = w*Double(original.width)/(2*Double(original.height))
        return [max(0,min(1-w,cx-w/2)),max(0,min(1-h,cy-h/2)),w,h]
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading,spacing: 18) {
                HStack { VStack(alignment: .leading) { Text(art.title).font(.title2);Text(art.artistDisplayName).foregroundStyle(.secondary) };Spacer();Button(store.state.disabled.contains(art.id) ? "启用轮换" : "停用此构图") { store.toggle(art) }.disabled(store.busy) }
                HStack(alignment: .top,spacing: 18) {
                    VStack(alignment: .leading) {
                        Text("当前成品").font(.caption).foregroundStyle(.secondary)
                        if let image = PaintingLibrary.image(for: art) { Image(nsImage: image).resizable().aspectRatio(2,contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12)) }
                    }
                    VStack(alignment: .leading) {
                        Text("调整后预览").font(.caption).foregroundStyle(.secondary)
                        if let original { ArtCropPreview(image: original,crop: crop,full: full).aspectRatio(2,contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 12)) }
                    }
                }
                if let original {
                    Text("原图 · 拖动选框，调整取景大小，保持 2:1").font(.caption).foregroundStyle(.secondary)
                    GeometryReader { geo in
                        let iw = Double(original.width),ih = Double(original.height),scale = min(geo.size.width/iw,geo.size.height/ih),w = iw*scale,h = ih*scale,x = (geo.size.width-w)/2,y = (geo.size.height-h)/2,c = crop
                        ZStack(alignment: .topLeading) {
                            Color.black.opacity(0.08)
                            Image(decorative: original,scale: 1).resizable().frame(width: w,height: h).offset(x: x,y: y)
                            if !full {
                                Rectangle().stroke(.orange.opacity(0.9),lineWidth: 2).background(.white.opacity(0.05)).frame(width: c[2]*w,height: c[3]*h).offset(x: x+c[0]*w,y: y+c[1]*h)
                                    .gesture(DragGesture().onChanged { value in
                                        if dragStart == nil { dragStart = CGPoint(x: cx,y: cy) }
                                        cx = max(c[2]/2,min(1-c[2]/2,Double(dragStart!.x)+value.translation.width/w));cy = max(c[3]/2,min(1-c[3]/2,Double(dragStart!.y)+value.translation.height/h))
                                    }.onEnded { _ in dragStart = nil })
                            }
                        }.clipShape(RoundedRectangle(cornerRadius: 12))
                    }.frame(height: 340)
                    Toggle("保留整幅（适合折扇）",isOn: $full)
                    if !full {
                        HStack { Text("取景大小");Slider(value: $width,in: min(0.02,Double(original.height)/Double(original.width))...min(1,2*Double(original.height)/Double(original.width)));Text("\(Int(crop[2]*Double(original.width))) × \(Int(crop[3]*Double(original.height)))").font(.caption).monospacedDigit() }
                        if crop[2]*Double(original.width)<960 { Text("选区小于成品尺寸，可能不够清晰。可以扩大取景。").font(.caption).foregroundStyle(.secondary) }
                    }
                    HStack {
                        Button("保存构图") { Task { await store.save(art,image: original,crop: crop,full: full,asNew: false) } }.buttonStyle(.borderedProminent)
                        Button("另存为新构图") { Task { await store.save(art,image: original,crop: crop,full: full,asNew: true) } }
                        if PaintingLibrary.defaults.contains(where: { $0.id == art.id }) { Button("恢复默认") { store.restore(art) } }
                        if store.state.imports.contains(where: { $0.id == art.id }) { Button("移除个人构图",systemImage: "trash") { store.removePersonal(art) } }
                        Spacer()
                        if let url = URL(string: art.objectURL),url.scheme == "https" { Link("馆藏来源",destination: url) }
                    }.disabled(store.busy)
                } else { Text(error.isEmpty ? "正在读取原图…" : error).foregroundStyle(.secondary) }
            }.padding(24)
        }
        .task {
            guard let url = store.originalURL(art) else { error = "原图不可用，当前成品仍可停用。";return }
            do {
                let decoded = try await Task.detached { try ArtProcessing.decode(url) }.value
                try Task.checkCancellation()
                original = decoded
                if let original { let c = art.cropNormalized ?? ArtProcessing.initial(original);width = c[2];cx = c[0]+c[2]/2;cy = c[1]+c[3]/2;full = art.preserveFull ?? false }
            } catch is CancellationError {
                // Selection changed: do not publish a stale image or an error.
            } catch { self.error = error.localizedDescription }
        }
    }
}

private struct ArtCropPreview: View {
    let image: CGImage
    let crop: [Double]
    let full: Bool
    var body: some View {
        GeometryReader { geo in
            let iw = Double(image.width), ih = Double(image.height)
            let scale = full ? min(geo.size.width/iw,geo.size.height/ih) : geo.size.width/(crop[2]*iw)
            let x = full ? (geo.size.width-iw*scale)/2 : -crop[0]*iw*scale
            let y = full ? (geo.size.height-ih*scale)/2 : -crop[1]*ih*scale
            ZStack(alignment: .topLeading) {
                Color(red: 0.97,green: 0.95,blue: 0.92)
                Image(decorative: image,scale: 1).resizable().frame(width: iw*scale,height: ih*scale).offset(x: x,y: y)
            }.clipped()
        }
    }
}

private struct ArtThumbnail: View {
    let art: PaintingArtwork
    @ArtState private var thumbnail: CGImage?
    var body: some View {
        Group {
            if let thumbnail { Image(decorative: thumbnail,scale: 1).resizable().aspectRatio(2,contentMode: .fit) }
            else { Rectangle().fill(.quaternary) }
        }.task(id: art.file) {
            guard let url = PaintingLibrary.fileURL(for: art) else { return }
            thumbnail = nil
            let decoded = await Task.detached {
                guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil as CGImage? }
                return CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways: true,kCGImageSourceThumbnailMaxPixelSize: 136] as CFDictionary)
            }.value
            guard !Task.isCancelled else { return }
            thumbnail = decoded
        }
    }
}
