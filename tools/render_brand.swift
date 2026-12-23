import AppKit
import CoreGraphics
import Foundation

// Renders vivid, Apple TV+ / Raycast / Arc inspired Chromatic Prism icons,
// aurora splash screens, and transparent animation layers for LibreTV.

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
    // Deep velvet-indigo to cinema-black base
    let base = CGGradient(
        colorsSpace: cs,
        colors: [col(0.05, 0.03, 0.14, 1), col(0.02, 0.02, 0.06, 1), col(0.0, 0.0, 0.01, 1)] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.drawRadialGradient(
        base,
        startCenter: CGPoint(x: w * 0.5, y: h * 0.56), startRadius: 0,
        endCenter: CGPoint(x: w * 0.5, y: h * 0.5), endRadius: max(w, h) * 0.72,
        options: [.drawsAfterEndLocation]
    )

    ctx.saveGState()
    ctx.setBlendMode(.screen)
    // Electric Cyan wave (left-top)
    radialGlow(
        ctx,
        center: CGPoint(x: w * 0.30, y: h * 0.64),
        radius: max(w, h) * 0.46,
        colors: [col(0.0, 0.88, 1.0, 0.42 * intensity), col(0.0, 0.55, 0.95, 0.14 * intensity), col(0, 0, 0, 0)],
        locs: [0.0, 0.48, 1.0]
    )
    // Vivid Royal Violet core (center-top)
    radialGlow(
        ctx,
        center: CGPoint(x: w * 0.52, y: h * 0.58),
        radius: max(w, h) * 0.44,
        colors: [col(0.62, 0.25, 1.0, 0.50 * intensity), col(0.42, 0.12, 0.88, 0.16 * intensity), col(0, 0, 0, 0)],
        locs: [0.0, 0.5, 1.0]
    )
    // Solar Coral-Magenta-Gold burst (right-bottom)
    radialGlow(
        ctx,
        center: CGPoint(x: w * 0.72, y: h * 0.46),
        radius: max(w, h) * 0.42,
        colors: [col(1.0, 0.34, 0.42, 0.42 * intensity), col(1.0, 0.65, 0.20, 0.16 * intensity), col(0, 0, 0, 0)],
        locs: [0.0, 0.48, 1.0]
    )

    // Sweeping diagonal cinema light ribbons (vivid broadcast signal arcs)
    for i in 0..<3 {
        let shift = CGFloat(i - 1) * h * 0.08
        ctx.saveGState()
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -w * 0.1, y: h * 0.22 + shift))
        path.addCurve(
            to: CGPoint(x: w * 1.1, y: h * 0.78 + shift),
            control1: CGPoint(x: w * 0.32, y: h * 0.78 + shift),
            control2: CGPoint(x: w * 0.68, y: h * 0.22 + shift)
        )
        ctx.addPath(path)
        let ribbonColor: CGColor = i == 0
            ? col(0.0, 0.92, 1.0, 0.22 * intensity)
            : (i == 1 ? col(0.75, 0.35, 1.0, 0.24 * intensity) : col(1.0, 0.42, 0.35, 0.20 * intensity))
        ctx.setStrokeColor(ribbonColor)
        ctx.setLineWidth(h * (i == 1 ? 0.065 : 0.04))
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }
    ctx.restoreGState()
}

// Sculpted Chromatic Prism Squircle Emblem:
// Instead of a generic play triangle, 3 overlapping luminous glass prism blades
// form an iconic broadcast aperture / "L" + light-beam prism inside crystal dark glass.
func drawPrismEmblem(_ ctx: CGContext, center: CGPoint, size: CGFloat) {
    let cs = CGColorSpaceCreateDeviceRGB()
    let rect = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
    let r = size * 0.255

    // 1. Vivid multi-color halo behind the squircle
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    radialGlow(
        ctx,
        center: CGPoint(x: center.x - size * 0.18, y: center.y + size * 0.10),
        radius: size * 0.78,
        colors: [col(0.0, 0.90, 1.0, 0.42), col(0, 0, 0, 0)],
        locs: [0, 1]
    )
    radialGlow(
        ctx,
        center: CGPoint(x: center.x + size * 0.20, y: center.y - size * 0.12),
        radius: size * 0.78,
        colors: [col(1.0, 0.32, 0.48, 0.42), col(0, 0, 0, 0)],
        locs: [0, 1]
    )
    ctx.restoreGState()

    // 2. Squircle drop shadow + crystal midnight body
    let bodyPath = roundedRect(rect, r: r)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.07), blur: size * 0.18, color: col(0, 0, 0, 0.82))
    ctx.addPath(bodyPath)
    ctx.setFillColor(col(0.07, 0.06, 0.13, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // 3. Rich jewel gradient inside the squircle
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()

    let bgGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            col(0.14, 0.11, 0.28, 1.0),
            col(0.07, 0.06, 0.15, 1.0),
            col(0.04, 0.04, 0.09, 1.0),
        ] as CFArray,
        locations: [0.0, 0.52, 1.0]
    )!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: []
    )

    // Internal chromatic caustics
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    radialGlow(
        ctx,
        center: CGPoint(x: rect.minX + size * 0.22, y: rect.maxY - size * 0.20),
        radius: size * 0.65,
        colors: [col(0.0, 0.85, 1.0, 0.35), col(0, 0, 0, 0)],
        locs: [0, 1]
    )
    radialGlow(
        ctx,
        center: CGPoint(x: rect.maxX - size * 0.18, y: rect.minY + size * 0.22),
        radius: size * 0.68,
        colors: [col(1.0, 0.32, 0.52, 0.38), col(0, 0, 0, 0)],
        locs: [0, 1]
    )
    ctx.restoreGState()

    // 4. Sculpted Chromatic Broadcast Prism Mark (3 overlapping vibrant glass layers)
    // Layer A: Electric Cyan vertical-sweep prism wing (back-left, forms the "L" spine + signal)
    let wing1 = CGMutablePath()
    wing1.addRoundedRect(
        in: CGRect(x: center.x - size * 0.26, y: center.y - size * 0.25, width: size * 0.17, height: size * 0.50),
        cornerWidth: size * 0.075, cornerHeight: size * 0.075
    )
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.09, color: col(0.0, 0.90, 1.0, 0.70))
    ctx.addPath(wing1)
    ctx.clip()
    let g1 = CGGradient(
        colorsSpace: cs,
        colors: [col(0.45, 0.98, 1.0, 1.0), col(0.0, 0.78, 1.0, 1.0), col(0.18, 0.42, 1.0, 1.0)] as CFArray,
        locations: [0.0, 0.5, 1.0]
    )!
    ctx.drawLinearGradient(g1, start: CGPoint(x: center.x - size * 0.26, y: center.y + size * 0.25), end: CGPoint(x: center.x - size * 0.09, y: center.y - size * 0.25), options: [])
    ctx.restoreGState()

    // Layer B: Vivid Magenta-Violet diagonal broadcast beam (mid layer)
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    let beamPath = CGMutablePath()
    let bp1 = CGPoint(x: center.x - size * 0.18, y: center.y + size * 0.24)
    let bp2 = CGPoint(x: center.x + size * 0.29, y: center.y + size * 0.02)
    let bp3 = CGPoint(x: center.x - size * 0.18, y: center.y - size * 0.24)
    let bcr = size * 0.06
    beamPath.move(to: CGPoint(x: bp1.x, y: center.y))
    beamPath.addArc(tangent1End: bp1, tangent2End: bp2, radius: bcr)
    beamPath.addArc(tangent1End: bp2, tangent2End: bp3, radius: bcr)
    beamPath.addArc(tangent1End: bp3, tangent2End: bp1, radius: bcr)
    beamPath.closeSubpath()

    ctx.setShadow(offset: .zero, blur: size * 0.10, color: col(0.75, 0.28, 1.0, 0.75))
    ctx.addPath(beamPath)
    ctx.clip()
    let g2 = CGGradient(
        colorsSpace: cs,
        colors: [col(0.88, 0.40, 1.0, 0.96), col(0.54, 0.20, 1.0, 0.92), col(0.20, 0.55, 1.0, 0.88)] as CFArray,
        locations: [0.0, 0.5, 1.0]
    )!
    ctx.drawLinearGradient(g2, start: CGPoint(x: center.x - size * 0.15, y: center.y + size * 0.24), end: CGPoint(x: center.x + size * 0.29, y: center.y - size * 0.20), options: [])
    ctx.restoreGState()

    // Layer C: Luminous Solar Coral-Gold forward prism facet (creates 3D optical overlap + "L" foot)
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    let coralPath = CGMutablePath()
    let cp1 = CGPoint(x: center.x - size * 0.12, y: center.y - size * 0.24)
    let cp2 = CGPoint(x: center.x + size * 0.29, y: center.y - size * 0.01)
    let cp3 = CGPoint(x: center.x + size * 0.04, y: center.y - size * 0.24)
    coralPath.move(to: CGPoint(x: center.x - size * 0.08, y: center.y - size * 0.02))
    coralPath.addArc(tangent1End: cp2, tangent2End: cp3, radius: size * 0.055)
    coralPath.addArc(tangent1End: cp3, tangent2End: cp1, radius: size * 0.055)
    coralPath.addArc(tangent1End: cp1, tangent2End: CGPoint(x: center.x - size * 0.08, y: center.y + size * 0.08), radius: size * 0.055)
    coralPath.closeSubpath()

    ctx.setShadow(offset: .zero, blur: size * 0.10, color: col(1.0, 0.52, 0.24, 0.85))
    ctx.addPath(coralPath)
    ctx.clip()
    let g3 = CGGradient(
        colorsSpace: cs,
        colors: [col(1.0, 0.90, 0.52, 1.0), col(1.0, 0.48, 0.32, 0.98), col(0.98, 0.22, 0.52, 0.95)] as CFArray,
        locations: [0.0, 0.52, 1.0]
    )!
    ctx.drawLinearGradient(g3, start: CGPoint(x: center.x + size * 0.28, y: center.y), end: CGPoint(x: center.x - size * 0.14, y: center.y - size * 0.24), options: [])
    ctx.restoreGState()

    // Bright white-gold specular prism core spark at the focal intersection
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    radialGlow(
        ctx,
        center: CGPoint(x: center.x + size * 0.02, y: center.y + size * 0.02),
        radius: size * 0.22,
        colors: [col(1.0, 1.0, 1.0, 0.65), col(0.85, 0.92, 1.0, 0.15), col(0, 0, 0, 0)],
        locs: [0.0, 0.5, 1.0]
    )
    ctx.restoreGState()

    // 5. Apple top liquid-glass sheen arc
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: rect.minX - size * 0.22, y: rect.midY + size * 0.06, width: size * 1.44, height: size * 0.72))
    ctx.clip()
    let sheen = CGGradient(
        colorsSpace: cs,
        colors: [col(1, 1, 1, 0.26), col(1, 1, 1, 0.04), col(1, 1, 1, 0)] as CFArray,
        locations: [0.0, 0.58, 1.0]
    )!
    ctx.drawLinearGradient(sheen, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.midY), options: [])
    ctx.restoreGState()

    ctx.restoreGState() // end squircle clip

    // 6. Prismatic luminous outer border (cyan -> white -> coral)
    ctx.saveGState()
    let borderRect = rect.insetBy(dx: size * 0.014, dy: size * 0.014)
    let borderPath = roundedRect(borderRect, r: r - size * 0.012)
    ctx.addPath(borderPath)
    ctx.setLineWidth(max(1.5, size * 0.024))
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let rimGrad = CGGradient(
        colorsSpace: cs,
        colors: [col(0.35, 0.95, 1.0, 0.85), col(1.0, 1.0, 1.0, 0.45), col(1.0, 0.45, 0.58, 0.80)] as CFArray,
        locations: [0.0, 0.5, 1.0]
    )!
    ctx.drawLinearGradient(rimGrad, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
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
        .foregroundColor: NSColor(calibratedRed: 0.25, green: 0.90, blue: 1.0, alpha: 1.0),
        .kern: -fontSize * 0.015,
    ]))

    let sz = attr.size()
    let pt = NSPoint(x: (width - sz.width) / 2.0, y: centerY - sz.height / 2.0)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(calibratedRed: 0.35, green: 0.10, blue: 0.70, alpha: 0.85)
    shadow.shadowOffset = NSSize(width: 0, height: -fontSize * 0.04)
    shadow.shadowBlurRadius = fontSize * 0.26
    attr.addAttribute(.shadow, value: shadow, range: NSRange(location: 0, length: attr.length))
    attr.draw(at: pt)

    if let sub = subtitle {
        let subAttr = NSAttributedString(string: sub, attributes: [
            .font: NSFont.systemFont(ofSize: fontSize * 0.24, weight: .semibold),
            .foregroundColor: NSColor(calibratedWhite: 0.82, alpha: 0.92),
            .kern: fontSize * 0.07,
        ])
        let sSz = subAttr.size()
        subAttr.draw(at: NSPoint(x: (width - sSz.width) / 2.0, y: pt.y - sSz.height - fontSize * 0.22))
    }
    NSGraphicsContext.restoreGraphicsState()
}

func renderFocusIcon(_ w: Int, _ h: Int, _ path: String) throws {
    let ctx = makeCtx(w, h)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 1.05)
    drawPrismEmblem(ctx, center: CGPoint(x: wf * 0.5, y: hf * 0.60), size: min(wf, hf) * 0.48)
    drawWordmark(ctx, width: wf, centerY: hf * 0.20, fontSize: min(wf, hf) * 0.15)
    try savePNG(ctx.makeImage()!, to: path)
}

func renderSideIcon(_ w: Int, _ h: Int, _ path: String) throws {
    let ctx = makeCtx(w, h)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 0.9)
    drawPrismEmblem(ctx, center: CGPoint(x: wf * 0.5, y: hf * 0.5), size: min(wf, hf) * 0.80)
    try savePNG(ctx.makeImage()!, to: path)
}

func renderSplash(_ w: Int, _ h: Int, _ path: String) throws {
    let ctx = makeCtx(w, h)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawAuroraField(ctx, w: wf, h: hf, intensity: 1.15)
    drawPrismEmblem(ctx, center: CGPoint(x: wf * 0.5, y: hf * 0.60), size: hf * 0.34)
    drawWordmark(ctx, width: wf, centerY: hf * 0.32, fontSize: hf * 0.105, subtitle: "FREE  ·  OPEN SOURCE  ·  TV")
    try savePNG(ctx.makeImage()!, to: path)
}

// Transparent assets for the 60fps Roku SceneGraph animated opening intro!
func renderIntroLayers(_ outDir: String) throws {
    // 1. Standalone transparent emblem (320x320)
    let eCtx = makeCtx(320, 320)
    drawPrismEmblem(eCtx, center: CGPoint(x: 160, y: 160), size: 224)
    try savePNG(eCtx.makeImage()!, to: "\(outDir)/intro_emblem.png")

    // 2. Vivid aurora backdrop (1280x720) for GPU fade + scale bloom
    let aCtx = makeCtx(1280, 720)
    drawAuroraField(aCtx, w: 1280, h: 720, intensity: 1.25)
    try savePNG(aCtx.makeImage()!, to: "\(outDir)/intro_aurora.png")

    // 3. Crisp wordmark PNG (520x120) so the GPU animates Libre + cyan TV cleanly
    let wCtx = makeCtx(520, 120)
    drawWordmark(wCtx, width: 520, centerY: 64, fontSize: 76)
    try savePNG(wCtx.makeImage()!, to: "\(outDir)/intro_wordmark.png")
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "images"
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

for (name, w, h) in [
    ("mm_icon_focus_fhd.png", 540, 405),
    ("mm_icon_focus_hd.png", 290, 218),
    ("mm_icon_focus_sd.png", 214, 144),
] {
    try renderFocusIcon(w, h, "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}
for (name, w, h) in [("mm_icon_side_hd.png", 108, 69), ("mm_icon_side_sd.png", 80, 46)] {
    try renderSideIcon(w, h, "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}
for (name, w, h) in [("splash_fhd.png", 1920, 1080), ("splash_hd.png", 1280, 720), ("splash_sd.png", 720, 480)] {
    try renderSplash(w, h, "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name)")
}
try renderIntroLayers(outDir)
print("rendered intro animation layers (intro_emblem.png, intro_aurora.png, intro_wordmark.png)")
