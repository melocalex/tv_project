import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Renders all LibreTV Roku Store icons (opaque RGB PNG), vivid aurora splashes
// (compact JPEG), and 60fps SceneGraph intro + Tux eye-blink overlay patches
// around assets/brand/tux_master.png.

func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

func savePNG(_ image: CGImage, to path: String) throws {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "BrandRender", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        throw NSError(domain: "BrandRender", code: 2)
    }
}

func saveJPEG(_ image: CGImage, to path: String, quality: CGFloat = 0.84) throws {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw NSError(domain: "BrandRender", code: 3)
    }
    let opts: [CFString: Any] = [
        kCGImageDestinationLossyCompressionQuality: quality,
        kCGImageDestinationOptimizeColorForSharing: true,
    ]
    CGImageDestinationAddImage(dest, image, opts as CFDictionary)
    if !CGImageDestinationFinalize(dest) {
        throw NSError(domain: "BrandRender", code: 4)
    }
}

func makeCtx(_ w: Int, _ h: Int, opaque: Bool = false) -> CGContext {
    let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
    let ctx = CGContext(
        data: nil, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: alpha.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    return ctx
}

func radialGlow(_ ctx: CGContext, center: CGPoint, radius: CGFloat, colors: [CGColor], locs: [CGFloat]) {
    let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: locs)!
    ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [.drawsAfterEndLocation])
}

func roundedRect(_ rect: CGRect, r: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

func drawAuroraField(_ ctx: CGContext, w: CGFloat, h: CGFloat, intensity: CGFloat = 1.0) {
    let cs = CGColorSpaceCreateDeviceRGB()
    let base = CGGradient(
        colorsSpace: cs,
        colors: [col(0.03, 0.04, 0.14, 1), col(0.02, 0.01, 0.07, 1), col(0.0, 0.0, 0.01, 1)] as CFArray,
        locations: [0.0, 0.56, 1.0]
    )!
    ctx.drawRadialGradient(
        base,
        startCenter: CGPoint(x: w * 0.5, y: h * 0.56), startRadius: 0,
        endCenter: CGPoint(x: w * 0.5, y: h * 0.5), endRadius: max(w, h) * 0.74,
        options: [.drawsAfterEndLocation]
    )

    ctx.saveGState()
    ctx.setBlendMode(.screen)
    // Electric Cyan (matches Tux's left orbital arc)
    radialGlow(
        ctx,
        center: CGPoint(x: w * 0.28, y: h * 0.62),
        radius: max(w, h) * 0.48,
        colors: [col(0.0, 0.85, 1.0, 0.48 * intensity), col(0.0, 0.48, 0.98, 0.18 * intensity), col(0, 0, 0, 0)],
        locs: [0.0, 0.5, 1.0]
    )
    // Deep Electric Blue core
    radialGlow(
        ctx,
        center: CGPoint(x: w * 0.50, y: h * 0.55),
        radius: max(w, h) * 0.44,
        colors: [col(0.28, 0.26, 1.0, 0.45 * intensity), col(0.18, 0.10, 0.82, 0.14 * intensity), col(0, 0, 0, 0)],
        locs: [0.0, 0.5, 1.0]
    )
    // Vivid Violet-Magenta (matches Tux's right orbital ring & squircle rim)
    radialGlow(
        ctx,
        center: CGPoint(x: w * 0.74, y: h * 0.48),
        radius: max(w, h) * 0.46,
        colors: [col(0.76, 0.18, 1.0, 0.48 * intensity), col(0.55, 0.08, 0.85, 0.16 * intensity), col(0, 0, 0, 0)],
        locs: [0.0, 0.5, 1.0]
    )

    // Sweeping luminous orbital light ribbons matching Tux's cyan -> violet ring
    for i in 0..<3 {
        let shift = CGFloat(i - 1) * h * 0.075
        ctx.saveGState()
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -w * 0.1, y: h * 0.24 + shift))
        path.addCurve(
            to: CGPoint(x: w * 1.1, y: h * 0.76 + shift),
            control1: CGPoint(x: w * 0.34, y: h * 0.80 + shift),
            control2: CGPoint(x: w * 0.66, y: h * 0.20 + shift)
        )
        ctx.addPath(path)
        let ribbonColor: CGColor = i == 0
            ? col(0.0, 0.90, 1.0, 0.24 * intensity)
            : (i == 1 ? col(0.45, 0.35, 1.0, 0.26 * intensity) : col(0.80, 0.22, 1.0, 0.22 * intensity))
        ctx.setStrokeColor(ribbonColor)
        ctx.setLineWidth(h * (i == 1 ? 0.062 : 0.036))
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }
    ctx.restoreGState()
}

func drawTuxEmblem(_ ctx: CGContext, tux: CGImage, center: CGPoint, size: CGFloat) {
    let rect = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
    let r = size * 0.245

    // Soft cyan-to-violet neon bloom behind Tux squircle
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    radialGlow(
        ctx,
        center: CGPoint(x: center.x - size * 0.18, y: center.y + size * 0.06),
        radius: size * 0.82,
        colors: [col(0.0, 0.86, 1.0, 0.55), col(0, 0, 0, 0)],
        locs: [0, 1]
    )
    radialGlow(
        ctx,
        center: CGPoint(x: center.x + size * 0.18, y: center.y - size * 0.06),
        radius: size * 0.82,
        colors: [col(0.76, 0.18, 1.0, 0.55), col(0, 0, 0, 0)],
        locs: [0, 1]
    )
    ctx.restoreGState()

    // Crisp drop shadow + squircle-clipped Tux mascot
    let clipPath = roundedRect(rect, r: r)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.07), blur: size * 0.18, color: col(0, 0, 0, 0.85))
    ctx.addPath(clipPath)
    ctx.setFillColor(col(0.02, 0.02, 0.06, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(clipPath)
    ctx.clip()
    ctx.draw(tux, in: rect)
    ctx.restoreGState()
}

func drawWordmark(_ ctx: CGContext, width: CGFloat, centerY: CGFloat, fontSize: CGFloat, subtitle: String? = nil) {
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx

    let attr = NSMutableAttributedString()
    attr.append(NSAttributedString(string: "Open", attributes: [
        .font: NSFont.systemFont(ofSize: fontSize, weight: .heavy),
        .foregroundColor: NSColor(calibratedWhite: 1.0, alpha: 1.0),
        .kern: -fontSize * 0.03,
    ]))
    attr.append(NSAttributedString(string: "Sofa", attributes: [
        .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
        .foregroundColor: NSColor(calibratedRed: 0.18, green: 0.88, blue: 1.0, alpha: 1.0),
        .kern: -fontSize * 0.015,
    ]))

    let sz = attr.size()
    let pt = NSPoint(x: (width - sz.width) / 2.0, y: centerY - sz.height / 2.0)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(calibratedRed: 0.45, green: 0.12, blue: 0.90, alpha: 0.90)
    shadow.shadowOffset = NSSize(width: 0, height: -fontSize * 0.04)
    shadow.shadowBlurRadius = fontSize * 0.28
    attr.addAttribute(.shadow, value: shadow, range: NSRange(location: 0, length: attr.length))
    attr.draw(at: pt)

    if let sub = subtitle {
        let subAttr = NSAttributedString(string: sub, attributes: [
            .font: NSFont.systemFont(ofSize: fontSize * 0.24, weight: .semibold),
            .foregroundColor: NSColor(calibratedWhite: 0.86, alpha: 0.94),
            .kern: fontSize * 0.07,
        ])
        let sSz = subAttr.size()
        subAttr.draw(at: NSPoint(x: (width - sSz.width) / 2.0, y: pt.y - sSz.height - fontSize * 0.22))
    }
    NSGraphicsContext.restoreGraphicsState()
}

struct EyeBox {
    let minX: Int
    let maxX: Int
    let minY: Int
    let maxY: Int
}

func detectEyeBoxes(_ tux: CGImage) -> [EyeBox] {
    let w = tux.width, h = tux.height
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(
        data: &buf, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.draw(tux, in: CGRect(x: 0, y: 0, width: w, height: h))

    var visited = [Bool](repeating: false, count: w * h)
    var found: [(EyeBox, Int)] = []

    func isEyeWhite(_ x: Int, _ y: Int) -> Bool {
        let i = (y * w + x) * 4
        let r = Int(buf[i]), g = Int(buf[i + 1]), b = Int(buf[i + 2])
        // Exclude orange beak pixels (high R, lower B).
        if r > 150 && b < 110 { return false }
        return r > 120 && g > 120 && b > 120
    }

    // Upper head band strictly above the orange beak base.
    let yLo = Int(Double(h) * 0.22), yHi = Int(Double(h) * 0.34)
    let xLo = Int(Double(w) * 0.32), xHi = Int(Double(w) * 0.72)

    for y in yLo..<yHi {
        for x in xLo..<xHi {
            if visited[y * w + x] || !isEyeWhite(x, y) { continue }
            var q = [(x, y)]
            visited[y * w + x] = true
            var head = 0
            var minX = x, maxX = x, minY = y, maxY = y
            while head < q.count {
                let (cx, cy) = q[head]; head += 1
                if cx < minX { minX = cx }
                if cx > maxX { maxX = cx }
                if cy < minY { minY = cy }
                if cy > maxY { maxY = cy }
                for (nx, ny) in [(cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)] {
                    if nx >= xLo && nx < xHi && ny >= yLo && ny < yHi && !visited[ny * w + nx] && isEyeWhite(nx, ny) {
                        visited[ny * w + nx] = true
                        q.append((nx, ny))
                    }
                }
            }
            if q.count > 200 {
                found.append((EyeBox(minX: minX, maxX: maxX, minY: minY, maxY: maxY), q.count))
            }
        }
    }
    return found.sorted { $0.0.minX < $1.0.minX }.map { $0.0 }
}

func makeTuxBlinkVariant(_ tux: CGImage, eyes: [EyeBox], mode: String) -> CGImage {
    let w = tux.width, h = tux.height
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(
        data: &buf, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.draw(tux, in: CGRect(x: 0, y: 0, width: w, height: h))

    // Smoothly inpaint each eye box with surrounding dark navy/violet head pixels
    // so zero seams or bright ghosts appear, keeping the beak untouched.
    for eye in eyes {
        let padX = 5
        let padYTop = 5
        let padYBot = min(4, max(2, (eye.minX > w / 2) ? 3 : 5))
        let x0 = max(0, eye.minX - padX)
        let x1 = min(w - 1, eye.maxX + padX)
        let y0 = max(0, eye.minY - padYTop)
        let y1 = min(h - 1, eye.maxY + padYBot)

        var topSamples = [(Double, Double, Double)]()
        var botSamples = [(Double, Double, Double)]()
        for x in x0...x1 {
            let ti = (max(0, y0 - 2) * w + x) * 4
            var br = 0.0, bg = 0.0, bb = 0.0
            let by = min(h - 1, y1 + 2)
            let bi = (by * w + x) * 4
            // If bottom sample hits orange beak, clamp to dark median of top row.
            if Int(buf[bi]) > 80 && Int(buf[bi + 2]) < 90 {
                br = Double(buf[ti]); bg = Double(buf[ti + 1]); bb = Double(buf[ti + 2])
            } else {
                br = Double(buf[bi]); bg = Double(buf[bi + 1]); bb = Double(buf[bi + 2])
            }
            topSamples.append((Double(buf[ti]), Double(buf[ti + 1]), Double(buf[ti + 2])))
            botSamples.append((br, bg, bb))
        }

        for y in y0...y1 {
            let ty = Double(y - y0) / Double(max(1, y1 - y0))
            for x in x0...x1 {
                let idx = (y * w + x) * 4
                let r = Int(buf[idx]), g = Int(buf[idx + 1]), b = Int(buf[idx + 2])
                // Never paint over the orange beak.
                if r > 120 && g > 70 && b < 90 { continue }
                let sx = x - x0
                let (tr, tg, tb) = topSamples[sx]
                let (br, bg, bb) = botSamples[sx]
                let nr = tr * (1.0 - ty) + br * ty
                let ng = tg * (1.0 - ty) + bg * ty
                let nb = tb * (1.0 - ty) + bb * ty
                // Feathered blend on outer 3 px border of the patch.
                let distEdge = min(min(x - x0, x1 - x), min(y - y0, y1 - y))
                let blend = min(1.0, Double(distEdge + 1) / 3.0)
                buf[idx] = UInt8(max(0, min(255, Int(Double(r) * (1.0 - blend) + nr * blend))))
                buf[idx + 1] = UInt8(max(0, min(255, Int(Double(g) * (1.0 - blend) + ng * blend))))
                buf[idx + 2] = UInt8(max(0, min(255, Int(Double(b) * (1.0 - blend) + nb * blend))))
                buf[idx + 3] = 255
            }
        }
    }

    // Draw expressive eyelid arcs in CoreGraphics bottom-left coordinates.
    let drawCtx = CGContext(
        data: &buf, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    drawCtx.setAllowsAntialiasing(true)
    drawCtx.setShouldAntialias(true)
    drawCtx.setLineCap(.round)

    for (idx, eye) in eyes.enumerated() {
        let isLeft = (idx == 0)
        // Convert top-down eye box into CG bottom-left coordinates.
        let xStart = CGFloat(eye.minX) + (isLeft ? 3.0 : 2.0)
        let xEnd = CGFloat(eye.maxX) - (isLeft ? 3.0 : 2.0)
        let xMid = (xStart + xEnd) / 2.0
        let cgTop = CGFloat(h - eye.minY)
        let cgBot = CGFloat(h - eye.maxY)
        let boxH = cgTop - cgBot
        let strokeColor = isLeft
            ? col(0.92, 0.98, 1.0, 1.0)
            : col(0.96, 0.93, 1.0, 1.0)

        let path = CGMutablePath()
        if mode == "half" {
            // Squished gentle happy arc, lower in the eye well (mid-blink).
            let yBase = cgBot + boxH * 0.14
            let yPeak = cgBot + boxH * 0.72
            path.move(to: CGPoint(x: xStart, y: yBase + (isLeft ? 1 : -1)))
            path.addQuadCurve(
                to: CGPoint(x: xEnd, y: yBase + (isLeft ? 5 : 2)),
                control: CGPoint(x: xMid + (isLeft ? -2 : 2), y: yPeak)
            )
            drawCtx.addPath(path)
            drawCtx.setStrokeColor(strokeColor)
            drawCtx.setLineWidth(isLeft ? 12.5 : 9.5)
            drawCtx.strokePath()
        } else {
            // Sleek relaxed closed eyelid curve (subtle smile-blink).
            let yBase = cgBot + boxH * 0.36
            let yDip = cgBot + boxH * 0.08
            path.move(to: CGPoint(x: xStart, y: yBase + (isLeft ? 2 : 0)))
            path.addQuadCurve(
                to: CGPoint(x: xEnd, y: yBase + (isLeft ? 6 : 3)),
                control: CGPoint(x: xMid + (isLeft ? -1 : 1), y: yDip)
            )
            drawCtx.addPath(path)
            drawCtx.setStrokeColor(strokeColor)
            drawCtx.setLineWidth(isLeft ? 7.5 : 6.0)
            drawCtx.strokePath()
        }
    }

    return drawCtx.makeImage()!
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "images"
let masterPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "assets/brand/opensofa_master.png"
let noBlink = CommandLine.arguments.contains("--no-blink")
let previewStripPath = (CommandLine.arguments.count > 3 && CommandLine.arguments[3] != "--no-blink") ? CommandLine.arguments[3] : ""

guard let nsImg = NSImage(contentsOfFile: masterPath),
      let tux = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("Missing Tux master image at \(masterPath)")
}
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

// Channel Store icons: opaque 24-bit RGB PNG (smaller & Roku Store compliant).
for (name, w, h) in [
    ("mm_icon_focus_fhd.png", 540, 405),
    ("mm_icon_focus_hd.png", 290, 218),
    ("mm_icon_focus_sd.png", 214, 144),
] {
    let ctx = makeCtx(w, h, opaque: true)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 1.0)
    drawTuxEmblem(ctx, tux: tux, center: CGPoint(x: wf * 0.5, y: hf * 0.60), size: min(wf, hf) * 0.56)
    drawWordmark(ctx, width: wf, centerY: hf * 0.18, fontSize: min(wf, hf) * 0.155)
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}

for (name, w, h) in [("mm_icon_side_hd.png", 108, 69), ("mm_icon_side_sd.png", 80, 46)] {
    let ctx = makeCtx(w, h, opaque: true)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 0.9)
    drawTuxEmblem(ctx, tux: tux, center: CGPoint(x: wf * 0.5, y: hf * 0.5), size: min(wf, hf) * 0.86)
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}

// Splashes: compact high-quality JPEG (Roku OS & Store support JPEG; ~20x smaller than RGBA PNG).
for (name, w, h, q) in [
    ("splash_fhd.jpg", 1920, 1080, CGFloat(0.84)),
    ("splash_hd.jpg", 1280, 720, CGFloat(0.84)),
    ("splash_sd.jpg", 720, 480, CGFloat(0.84)),
] {
    let ctx = makeCtx(w, h, opaque: true)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 1.15)
    drawTuxEmblem(ctx, tux: tux, center: CGPoint(x: wf * 0.5, y: hf * 0.60), size: hf * 0.39)
    drawWordmark(ctx, width: wf, centerY: hf * 0.30, fontSize: hf * 0.105, subtitle: "FREE  ·  OPEN SOURCE  ·  TV")
    try saveJPEG(ctx.makeImage()!, to: "\(outDir)/\(name)", quality: q)
    print("rendered \(outDir)/\(name)")
}

// Intro animation layers (60fps SceneGraph)
let eCtx = makeCtx(320, 320)
drawTuxEmblem(eCtx, tux: tux, center: CGPoint(x: 160, y: 160), size: 248)
let emblemOpen = eCtx.makeImage()!
try savePNG(emblemOpen, to: "\(outDir)/intro_emblem.png")

let eyes = noBlink ? [] : detectEyeBoxes(tux)
print("detected \(eyes.count) eyes (noBlink=\(noBlink)): \(eyes)")
if noBlink {
    let blank = makeCtx(1, 1)
    try savePNG(blank.makeImage()!, to: "\(outDir)/intro_eyes_half.png")
    try savePNG(blank.makeImage()!, to: "\(outDir)/intro_eyes_closed.png")
    print("rendered transparent blink patches for OpenSofa")
} else if eyes.count == 2 {
    let cropRect = CGRect(x: 122, y: 92, width: 88, height: 30)
    let tuxHalf = makeTuxBlinkVariant(tux, eyes: eyes, mode: "half")
    let hCtx = makeCtx(320, 320)
    drawTuxEmblem(hCtx, tux: tuxHalf, center: CGPoint(x: 160, y: 160), size: 248)
    let emblemHalf = hCtx.makeImage()!
    if let patch = emblemHalf.cropping(to: cropRect) {
        try savePNG(patch, to: "\(outDir)/intro_eyes_half.png")
        print("rendered \(outDir)/intro_eyes_half.png (\(patch.width)x\(patch.height))")
    }

    let tuxClosed = makeTuxBlinkVariant(tux, eyes: eyes, mode: "closed")
    let cCtx = makeCtx(320, 320)
    drawTuxEmblem(cCtx, tux: tuxClosed, center: CGPoint(x: 160, y: 160), size: 248)
    let emblemClosed = cCtx.makeImage()!
    if let patch = emblemClosed.cropping(to: cropRect) {
        try savePNG(patch, to: "\(outDir)/intro_eyes_closed.png")
        print("rendered \(outDir)/intro_eyes_closed.png (\(patch.width)x\(patch.height))")
    }

    if !previewStripPath.isEmpty {
        let strip = makeCtx(960, 320, opaque: true)
        strip.setFillColor(col(0.03, 0.04, 0.12, 1.0))
        strip.fill(CGRect(x: 0, y: 0, width: 960, height: 320))
        strip.draw(emblemOpen, in: CGRect(x: 0, y: 0, width: 320, height: 320))
        strip.draw(emblemHalf, in: CGRect(x: 320, y: 0, width: 320, height: 320))
        strip.draw(emblemClosed, in: CGRect(x: 640, y: 0, width: 320, height: 320))
        try savePNG(strip.makeImage()!, to: previewStripPath)
        print("rendered preview strip \(previewStripPath)")
    }
}

let aCtx = makeCtx(1280, 720, opaque: true)
drawAuroraField(aCtx, w: 1280, h: 720, intensity: 1.2)
try saveJPEG(aCtx.makeImage()!, to: "\(outDir)/intro_aurora.jpg", quality: 0.82)

let wCtx = makeCtx(520, 120)
drawWordmark(wCtx, width: 520, centerY: 64, fontSize: 76)
try savePNG(wCtx.makeImage()!, to: "\(outDir)/intro_wordmark.png")
print("rendered optimized Tux intro layers")
