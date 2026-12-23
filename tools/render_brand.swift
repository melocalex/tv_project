import AppKit
import CoreGraphics
import Foundation

// Renders all LibreTV Roku Store icons, vivid aurora splashes, and 60fps intro
// layers around the Tux mascot emblem (assets/brand/tux_master.png).

func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

func savePNG(_ image: CGImage, to path: String) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "BrandRender", code: 1)
    }
    try data.write(to: URL(fileURLWithPath: path))
}

func makeCtx(_ w: Int, _ h: Int) -> CGContext {
    let ctx = CGContext(
        data: nil, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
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
    attr.append(NSAttributedString(string: "Libre", attributes: [
        .font: NSFont.systemFont(ofSize: fontSize, weight: .heavy),
        .foregroundColor: NSColor(calibratedWhite: 1.0, alpha: 1.0),
        .kern: -fontSize * 0.03,
    ]))
    attr.append(NSAttributedString(string: "TV", attributes: [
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

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "images"
let masterPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "assets/brand/tux_master.png"
guard let nsImg = NSImage(contentsOfFile: masterPath),
      let tux = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("Missing Tux master image at \(masterPath)")
}
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

for (name, w, h) in [
    ("mm_icon_focus_fhd.png", 540, 405),
    ("mm_icon_focus_hd.png", 290, 218),
    ("mm_icon_focus_sd.png", 214, 144),
] {
    let ctx = makeCtx(w, h)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 1.0)
    drawTuxEmblem(ctx, tux: tux, center: CGPoint(x: wf * 0.5, y: hf * 0.60), size: min(wf, hf) * 0.56)
    drawWordmark(ctx, width: wf, centerY: hf * 0.18, fontSize: min(wf, hf) * 0.155)
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}

for (name, w, h) in [("mm_icon_side_hd.png", 108, 69), ("mm_icon_side_sd.png", 80, 46)] {
    let ctx = makeCtx(w, h)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 0.9)
    drawTuxEmblem(ctx, tux: tux, center: CGPoint(x: wf * 0.5, y: hf * 0.5), size: min(wf, hf) * 0.86)
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}

for (name, w, h) in [("splash_fhd.png", 1920, 1080), ("splash_hd.png", 1280, 720), ("splash_sd.png", 720, 480)] {
    let ctx = makeCtx(w, h)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 1.15)
    drawTuxEmblem(ctx, tux: tux, center: CGPoint(x: wf * 0.5, y: hf * 0.60), size: hf * 0.39)
    drawWordmark(ctx, width: wf, centerY: hf * 0.30, fontSize: hf * 0.105, subtitle: "FREE  ·  OPEN SOURCE  ·  TV")
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}

// Intro animation layers (60fps SceneGraph)
let eCtx = makeCtx(320, 320)
drawTuxEmblem(eCtx, tux: tux, center: CGPoint(x: 160, y: 160), size: 248)
try savePNG(eCtx.makeImage()!, to: "\(outDir)/intro_emblem.png")

let aCtx = makeCtx(1280, 720)
drawAuroraField(aCtx, w: 1280, h: 720, intensity: 1.2)
try savePNG(aCtx.makeImage()!, to: "\(outDir)/intro_aurora.png")

let wCtx = makeCtx(520, 120)
drawWordmark(wCtx, width: 520, centerY: 64, fontSize: 76)
try savePNG(wCtx.makeImage()!, to: "\(outDir)/intro_wordmark.png")
print("rendered Tux intro layers")
