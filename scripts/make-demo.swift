// Turns the keyframes from a demo run into a Screen Studio style video:
// a title card with the logo, then the window on a gradient with a smooth
// cursor, click ripples and gentle zooms, then the title card again.
//
//   swift scripts/make-demo.swift <frames-folder> <out.mp4> [out.gif]
//
// The frames come from running the debug build with SLATE_DEMO set (see README).
import AppKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: make-demo <frames> <out.mp4> [out.gif]"); exit(1) }
let framesDir = URL(fileURLWithPath: args[1])
let mp4URL = URL(fileURLWithPath: args[2])
let gifURL = args.count > 3 ? URL(fileURLWithPath: args[3]) : nil

struct Key: Decodable {
    let file: String; let x: Double; let y: Double; let click: Bool; let typing: Bool
    let hold: Double; let zx: Double; let zy: Double; let zs: Double; let w: Double; let h: Double
}
let keys = try JSONDecoder().decode([Key].self, from: Data(contentsOf: framesDir.appendingPathComponent("timeline.json")))

// MARK: Timeline -> per-frame camera, cursor and image

let fps = 30.0
struct Shot { var image: Int; var cx, cy: Double; var zx, zy, zs: Double; var clickAge: Double?; var intro: Double; var outro: Double }

func smooth(_ t: Double) -> Double { let t = min(max(t, 0), 1); return t * t * t * (t * (t * 6 - 15) + 10) }
func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

var shots: [Shot] = []
var cur = (x: keys[0].x, y: keys[0].y, zx: keys[0].zx, zy: keys[0].zy, zs: keys[0].zs)
let introLen = 0.7, outroLen = 0.6

for (i, k) in keys.enumerated() {
    let dist = hypot(k.x - cur.x, k.y - cur.y)
    let zoomChange = abs(k.zs - cur.zs) > 0.01 || hypot(k.zx - cur.zx, k.zy - cur.zy) > 1
    if !k.typing && (dist > 2 || zoomChange) {
        // Glide the cursor (and camera) over the previous frame.
        let dur = max(0.45, min(0.9, 0.3 + dist / 900)) + (zoomChange ? 0.15 : 0)
        let n = Int(dur * fps)
        let from = cur
        for f in 0..<n {
            let t = smooth(Double(f + 1) / Double(n))
            shots.append(Shot(image: max(i - 1, 0), cx: lerp(from.x, k.x, t), cy: lerp(from.y, k.y, t),
                              zx: lerp(from.zx, k.zx, t), zy: lerp(from.zy, k.zy, t), zs: lerp(from.zs, k.zs, t),
                              clickAge: nil, intro: 1, outro: 1))
        }
    }
    cur = (k.x, k.y, k.zx, k.zy, k.zs)
    let holdFrames = max(1, Int((k.hold + (k.click ? 0.15 : 0)) * fps))
    for f in 0..<holdFrames {
        shots.append(Shot(image: i, cx: k.x, cy: k.y, zx: k.zx, zy: k.zy, zs: k.zs,
                          clickAge: k.click ? Double(f) / fps : nil, intro: 1, outro: 1))
    }
}
// Fade in and out
let introN = Int(introLen * fps), outroN = Int(outroLen * fps)
for f in 0..<min(introN, shots.count) { shots[f].intro = smooth(Double(f) / Double(introN)) }
for f in 0..<min(outroN, shots.count) { shots[shots.count - 1 - f].outro = smooth(Double(f) / Double(outroN)) }

// MARK: Drawing

let W = 1920, H = 1080
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

var cache: [Int: CGImage] = [:]
func image(_ i: Int) -> CGImage {
    if let img = cache[i] { return img }
    if cache.count > 3 { cache.removeAll() }
    let src = CGImageSourceCreateWithURL(framesDir.appendingPathComponent(keys[i].file) as CFURL, nil)!
    let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    cache[i] = img
    return img
}

let background: CGImage = {
    let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
    let g = CGGradient(colorsSpace: space, colors: [rgb(0x1B2433), rgb(0x3A4A66), rgb(0xC98A3A)] as CFArray,
                       locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])
    // Soft glow behind the window
    let glow = CGGradient(colorsSpace: space, colors: [rgb(0xF2B45A, 0.22), rgb(0xF2B45A, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: W / 2, y: H / 2), startRadius: 0,
                           endCenter: CGPoint(x: W / 2, y: H / 2), endRadius: 900, options: [])
    return ctx.makeImage()!
}()

func cursorPath() -> CGPath {
    // A classic arrow pointer, tip at (0,0), pointing up-left, in a y-down space.
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 0, y: 0))
    p.addLine(to: CGPoint(x: 0, y: 22))
    p.addLine(to: CGPoint(x: 5.2, y: 17))
    p.addLine(to: CGPoint(x: 8.8, y: 25.2))
    p.addLine(to: CGPoint(x: 12.4, y: 23.6))
    p.addLine(to: CGPoint(x: 8.9, y: 15.6))
    p.addLine(to: CGPoint(x: 16, y: 15.6))
    p.closeSubpath()
    return p
}
let arrow = cursorPath()

func render(_ s: Shot, into ctx: CGContext) {
    ctx.draw(background, in: CGRect(x: 0, y: 0, width: W, height: H))

    let k = keys[s.image]
    let base = Double(H) * 0.86 / k.h                     // canvas px per window point at zoom 1
    let scale = base * s.zs * lerp(0.94, 1, s.intro)
    // Camera focus drifts from the window centre to the zoom point as we zoom in.
    let pull = min(1, max(0, (s.zs - 1) / 0.5))
    let fx = lerp(k.w / 2, s.zx, pull), fy = lerp(k.h / 2, s.zy, pull)
    // Window rect in canvas (y-down for now)
    var left = Double(W) / 2 - fx * scale, top = Double(H) / 2 - fy * scale
    // When zoomed in past the canvas, don't let the window's edge drift into view.
    let ww = k.w * scale, wh = k.h * scale
    if ww > Double(W) { left = min(0, max(Double(W) - ww, left)) }
    if wh > Double(H) { top = min(0, max(Double(H) - wh, top)) }
    let rect = CGRect(x: left, y: Double(H) - top - k.h * scale, width: k.w * scale, height: k.h * scale)
    let alpha = CGFloat(s.intro * s.outro)

    ctx.saveGState()
    ctx.setAlpha(alpha)
    let radius = 11 * scale
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 70, color: rgb(0x000000, 0.55))
    ctx.addPath(path); ctx.setFillColor(rgb(0x1E1E1E)); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(path); ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(image(s.image), in: rect)
    ctx.restoreGState()
    // Hairline border like a real window
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.addPath(path); ctx.setStrokeColor(rgb(0xFFFFFF, 0.12)); ctx.setLineWidth(1.5); ctx.strokePath()
    ctx.restoreGState()

    // Cursor
    let px = left + s.cx * scale, py = top + s.cy * scale
    let pt = CGPoint(x: px, y: Double(H) - py)
    ctx.saveGState(); ctx.setAlpha(alpha)
    if let age = s.clickAge, age < 0.5 {
        let t = age / 0.5
        let r = lerp(8, 46, smooth(t))
        ctx.setStrokeColor(rgb(0xF2B45A, CGFloat(0.85 * (1 - t))))
        ctx.setLineWidth(CGFloat(lerp(5, 1.5, t)))
        ctx.strokeEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
        ctx.setFillColor(rgb(0xF2B45A, CGFloat(0.25 * (1 - t))))
        ctx.fillEllipse(in: CGRect(x: pt.x - r * 0.6, y: pt.y - r * 0.6, width: r * 1.2, height: r * 1.2))
    }
    var press = 1.0
    if let age = s.clickAge, age < 0.25 { press = 1 - 0.18 * sin(.pi * age / 0.25) }
    let size = 1.6 * press * min(1.25, max(1, s.zs * 0.85))
    ctx.translateBy(x: pt.x, y: pt.y)
    ctx.scaleBy(x: size, y: -size)
    ctx.setShadow(offset: CGSize(width: 0, height: 2), blur: 6, color: rgb(0x000000, 0.45))
    ctx.addPath(arrow); ctx.setFillColor(rgb(0x111111)); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(arrow); ctx.setStrokeColor(rgb(0xFFFFFF)); ctx.setLineWidth(1.6); ctx.setLineJoin(.round); ctx.strokePath()
    ctx.restoreGState()
}

// MARK: Title card

let iconImage: CGImage = {
    let url = URL(fileURLWithPath: CommandLine.arguments[0])
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/AppIcon-1024.png")
    let fallback = URL(fileURLWithPath: "Resources/AppIcon-1024.png")
    let src = CGImageSourceCreateWithURL(url as CFURL, nil) ?? CGImageSourceCreateWithURL(fallback as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!
}()

/// The logo, name and tagline. `t` runs 0 to 1 through the reveal; `fade` scales everything.
func renderCard(t: Double, fade: Double, into ctx: CGContext) {
    ctx.draw(background, in: CGRect(x: 0, y: 0, width: W, height: H))
    let cx = Double(W) / 2, cy = Double(H) / 2

    // Icon pops in with a little overshoot
    let it = smooth(t / 0.45)
    let pop = it < 1 ? lerp(0.6, 1.0, it) + 0.06 * sin(.pi * it) : 1
    // Draw just the rounded tile (the PNG's own margin and baked shadow look
    // like a dark box on this background), with a soft shadow of our own.
    let tileSize = 250 * pop
    let tile = CGRect(x: cx - tileSize / 2, y: cy + 110 - tileSize / 2, width: tileSize, height: tileSize)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: tileSize * 0.27, cornerHeight: tileSize * 0.27, transform: nil)
    ctx.saveGState()
    ctx.setAlpha(CGFloat(it * fade))
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 40, color: rgb(0x000000, 0.35))
    ctx.addPath(tilePath); ctx.setFillColor(rgb(0x1C2233)); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(tilePath); ctx.clip()
    ctx.interpolationQuality = .high
    // The tile fills the middle 824 of the icon's 1024 px.
    let px = Double(iconImage.width) / 1024
    let inner = iconImage.cropping(to: CGRect(x: 101 * px, y: 101 * px, width: 822 * px, height: 822 * px))!
    ctx.draw(inner, in: tile)
    ctx.restoreGState()

    // Name and tagline slide up and fade in
    let gfx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = gfx
    func line(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, y: Double, start: Double, kern: CGFloat) {
        let lt = smooth((t - start) / 0.35)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color.withAlphaComponent(CGFloat(lt * fade) * color.alphaComponent),
            .kern: kern,
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let sz = str.size()
        str.draw(at: NSPoint(x: cx - sz.width / 2, y: y - 18 * (1 - lt)))
    }
    line("Slate", size: 92, weight: .bold, color: .white, y: cy - 175, start: 0.25, kern: -1.5)
    line("A quiet daily log for your Mac", size: 34, weight: .regular,
         color: NSColor(white: 1, alpha: 0.72), y: cy - 235, start: 0.45, kern: 0)
    NSGraphicsContext.restoreGraphicsState()
}

let cardIn = Int(2.2 * fps)       // opening card length
let cardOut = Int(2.4 * fps)      // closing card length

// MARK: Video

try? FileManager.default.removeItem(at: mp4URL)
let writer = try AVAssetWriter(outputURL: mp4URL, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)

enum Frame { case card(t: Double, fade: Double), shot(Shot) }
var frames: [Frame] = []
for f in 0..<cardIn {
    let t = Double(f) / fps
    // Hold, then fade the card out as the app fades in.
    frames.append(.card(t: t / 1.4, fade: 1 - smooth((t - 1.8) / 0.4)))
}
frames += shots.map { .shot($0) }
for f in 0..<cardOut {
    let t = Double(f) / fps
    frames.append(.card(t: t / 1.4, fade: 1))
}

var gifFrames: [CGImage] = []
for (n, frame) in frames.enumerated() {
    while !input.isReadyForMoreMediaData { usleep(2000) }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    let buf = pb!
    CVPixelBufferLockBaseAddress(buf, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: W, height: H, bitsPerComponent: 8,
                        bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    switch frame {
    case let .card(t, fade): renderCard(t: t, fade: fade, into: ctx)
    case let .shot(shot): render(shot, into: ctx)
    }
    if gifURL != nil && n % 3 == 0, let img = ctx.makeImage() { gifFrames.append(img) }
    CVPixelBufferUnlockBaseAddress(buf, [])
    adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(n), timescale: CMTimeScale(fps)))
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
print("Wrote \(mp4URL.path): \(frames.count) frames, \(String(format: "%.1f", Double(frames.count) / fps))s")

// MARK: GIF (10 fps, 800 px wide) for the README

if let gifURL {
    let gw = 800, gh = gw * H / W
    let dest = CGImageDestinationCreateWithURL(gifURL as CFURL, UTType.gif.identifier as CFString, gifFrames.count, nil)!
    CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    for img in gifFrames {
        let ctx = CGContext(data: nil, width: gw, height: gh, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: gw, height: gh))
        CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.1]] as CFDictionary)
    }
    CGImageDestinationFinalize(dest)
    print("Wrote \(gifURL.path): \(gifFrames.count) frames")
}
