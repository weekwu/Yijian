// Offline tool only. Compile with the macOS SDK; never included in the app targets.
import Foundation
import ImageIO
import CoreGraphics
let input = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2])
guard let source = CGImageSourceCreateWithURL(input as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fatalError("Unreadable image") }
let w = image.width, h = image.height
// Analyze a small copy, independently of original resolution.
let aw = 480, ah = max(1, Int(Double(h) / Double(w) * 480))
var pixels = [UInt8](repeating: 0, count: aw * ah * 4)
pixels.withUnsafeMutableBytes { bytes in
    let c = CGContext(data: bytes.baseAddress, width: aw, height: ah, bitsPerComponent: 8, bytesPerRow: aw * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.draw(image, in: CGRect(x: 0, y: 0, width: aw, height: ah))
}
func rgb(_ x: Int, _ y: Int) -> [Double] {
    let i = (y * aw + x) * 4
    return (0..<3).map { Double(pixels[i + $0]) }
}
func distance(_ a: [Double], _ b: [Double]) -> Double { zip(a,b).map { abs($0-$1) }.reduce(0,+) / 3 }
func sideColor(_ x: Int) -> [Double]? {
    let samples = stride(from: ah/10, to: ah*9/10, by: max(1,ah/60)).map { rgb(x,$0) }
    let median = (0..<3).map { channel in samples.map { $0[channel] }.sorted()[samples.count/2] }
    guard median.reduce(0,+)/3 > 155,
          samples.filter({ distance($0,median) < 15 }).count * 100 / samples.count > 85 else { return nil }
    return median
}
let leftColor = sideColor(aw/40), rightColor = sideColor(aw-aw/40-1)
var left = 0, right = aw
let ys = Array(stride(from: ah/5, to: ah*4/5, by: max(1,ah/80)))
if let color = leftColor {
    let bounds = ys.map { y -> Int in
        var x = aw/40
        while x < aw/3 && distance(rgb(x,y),color) < 25 { x += 1 }
        return x
    }.sorted()
    let detected = bounds[min(bounds.count-1, bounds.count*9/10)]
    if detected >= aw/25 && detected < aw/3 { left = detected + 5 }
}
if let color = rightColor {
    let bounds = ys.map { y -> Int in
        var x = aw-aw/40-1
        while x > aw*2/3 && distance(rgb(x,y),color) < 25 { x -= 1 }
        return x+1
    }.sorted()
    let detected = bounds[bounds.count/10]
    if aw-detected >= aw/25 && detected > aw*2/3 { right = detected - 5 }
}
func rowColor(_ y: Int) -> [Double]? {
    let samples = stride(from: aw/10, to: aw*9/10, by: max(1,aw/60)).map { rgb($0,y) }
    let median = (0..<3).map { channel in samples.map { $0[channel] }.sorted()[samples.count/2] }
    guard median.reduce(0,+)/3 > 155,
          samples.filter({ distance($0,median) < 15 }).count * 100 / samples.count > 85 else { return nil }
    return median
}
var top=0, bottom=ah
let xs = Array(stride(from: aw/5, to: aw*4/5, by: max(1,aw/80)))
if let color=rowColor(ah/40) {
    let bounds=xs.map { x -> Int in
        var y=ah/40
        while y<ah/3 && distance(rgb(x,y),color)<25 { y += 1 }
        return y
    }.sorted()
    let found=bounds[bounds.count*9/10]
    if found>=ah/25 && found<ah/3 { top=found+3 }
}
if let color=rowColor(ah-ah/40-1) {
    let bounds=xs.map { x -> Int in
        var y=ah-ah/40-1
        while y>ah*2/3 && distance(rgb(x,y),color)<25 { y -= 1 }
        return y+1
    }.sorted()
    let found=bounds[bounds.count/10]
    if ah-found>=ah/25 && found>ah*2/3 { bottom=found-3 }
}
var rect = CGRect(x: Double(left)/Double(aw), y: Double(top)/Double(ah), width: Double(right-left)/Double(aw), height: Double(bottom-top)/Double(ah))
if CommandLine.arguments.count == 7 {
    rect = CGRect(x: Double(CommandLine.arguments[3])!, y: Double(CommandLine.arguments[4])!, width: Double(CommandLine.arguments[5])!, height: Double(CommandLine.arguments[6])!)
}
let preserve = CommandLine.arguments.count == 4 && CommandLine.arguments[3] == "preserve"
if preserve { rect = CGRect(x:0,y:0,width:1,height:1) }
var crop = CGRect(x: rect.minX*Double(w), y: rect.minY*Double(h), width: rect.width*Double(w), height: rect.height*Double(h))
let cw = preserve ? crop.width : min(crop.width,crop.height*2), ch = preserve ? crop.height : cw/2
crop = CGRect(x: crop.midX-cw/2,y:crop.midY-ch/2,width:cw,height:ch).integral.intersection(CGRect(x:0,y:0,width:w,height:h))
guard crop.width > 0, crop.height > 0 else { fatalError("Invalid crop") }
let normalized = [crop.minX/Double(w),crop.minY/Double(h),crop.width/Double(w),crop.height/Double(h)]
if crop == CGRect(x:0,y:0,width:w,height:h) && w == 960 && h == 480 {
    try FileManager.default.copyItem(at:input,to:output)
} else {
    let cut=image.cropping(to:crop)!
    let c=CGContext(data:nil,width:960,height:480,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high
    c.setFillColor(CGColor(red:0.97,green:0.95,blue:0.92,alpha:1)); c.fill(CGRect(x:0,y:0,width:960,height:480))
    let scale = min(960 / crop.width,480 / crop.height)
    let dw = preserve ? crop.width*scale : 960, dh = preserve ? crop.height*scale : 480
    c.draw(cut,in:CGRect(x:(960-dw)/2,y:(480-dh)/2,width:dw,height:dh))
    let destination=CGImageDestinationCreateWithURL(output as CFURL,"public.jpeg" as CFString,1,nil)!
    CGImageDestinationAddImage(destination,c.makeImage()!,[kCGImageDestinationLossyCompressionQuality:0.86] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { fatalError("Encode failed") }
}
print(String(data:try JSONSerialization.data(withJSONObject:normalized),encoding:.utf8)!)
