import AppKit
import CoreGraphics
import Foundation

// Renders flagship Apple TV / macOS Liquid Glass icons & opening splash for LibreTV
// using native CoreGraphics + SF Pro typography. Zero external dependencies.

func cgColor(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

func savePNG(_ image: CGImage, to path: String) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "BrandRender", code: 1)
    }
    try data.write(to: URL(fileURLWithPath: path))
}

func makeContext(width: Int, height: Int) -> CGContext {
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    return ctx
}

func drawRadialGlow(
    _ ctx: CGContext,
    center: CGPoint,
    radius: CGFloat,
    inner: CGColor,
    mid: CGColor,
    outer: CGColor
) {
    let cs = CGColorSpaceCreateDeviceRGB()
    let grad = CGGradient(colorsSpace: cs, colors: [inner, mid, outer] as CFArray, locations: [0.0, 0.48, 1.0])!
    ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [.drawsAfterEndLocation])
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func drawGlassEmblem(_ ctx: CGContext, center: CGPoint, size: CGFloat) {
    let cs = CGColorSpaceCreateDeviceRGB()
    let rect = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
    let r = size * 0.245 // Apple squircle-like corner ratio

    // 1. Soft ambient drop shadow & warm amber under-glow
    ctx.saveGState()
    drawRadialGlow(
        ctx,
        center: CGPoint(x: center.x, y: center.y - size * 0.06),
        radius: size * 0.92,
        inner: cgColor(0.96, 0.70, 0.26, 0.28),
        mid: cgColor(0.96, 0.62, 0.18, 0.09),
        outer: cgColor(0.0, 0.0, 0.0, 0.0)
    )
    ctx.restoreGState()

    // 2. Sculpted smoked-obsidian squircle body with shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.08), blur: size * 0.18, color: cgColor(0, 0, 0, 0.75))
    let bodyPath = roundedRectPath(rect, radius: r)
    ctx.addPath(bodyPath)
    ctx.setFillColor(cgColor(0.08, 0.09, 0.12, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // 3. Multi-stop liquid glass surface gradient clipped inside squircle
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()

    let bodyGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            cgColor(0.20, 0.22, 0.27, 1.0),
            cgColor(0.10, 0.11, 0.15, 1.0),
            cgColor(0.05, 0.06, 0.08, 1.0),
        ] as CFArray,
        locations: [0.0, 0.45, 1.0]
    )!
    ctx.drawLinearGradient(
        bodyGrad,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.minY),
        options: []
    )

    // Subtle internal warm refraction pool behind play prism
    drawRadialGlow(
        ctx,
        center: CGPoint(x: center.x + size * 0.02, y: center.y - size * 0.02),
        radius: size * 0.56,
        inner: cgColor(1.0, 0.74, 0.28, 0.26),
        mid: cgColor(0.95, 0.60, 0.16, 0.08),
        outer: cgColor(0, 0, 0, 0)
    )

    // Apple top-half curved specular glass reflection
    let glossRect = CGRect(
        x: rect.minX - size * 0.18,
        y: rect.midY + size * 0.04,
        width: size * 1.36,
        height: size * 0.72
    )
    ctx.saveGState()
    ctx.addEllipse(in: glossRect)
    ctx.clip()
    let glossGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            cgColor(1.0, 1.0, 1.0, 0.22),
            cgColor(1.0, 1.0, 1.0, 0.04),
            cgColor(1.0, 1.0, 1.0, 0.0),
        ] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.drawLinearGradient(
        glossGrad,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.midY),
        options: []
    )
    ctx.restoreGState()
    ctx.restoreGState()

    // 4. Fine metallic brushed-silver outer rim + crisp top specular hairline
    ctx.saveGState()
    ctx.addPath(roundedRectPath(rect.insetBy(dx: size * 0.012, dy: size * 0.012), radius: r - size * 0.01))
    ctx.setLineWidth(max(1.2, size * 0.022))
    ctx.setStrokeColor(cgColor(1.0, 1.0, 1.0, 0.24))
    ctx.strokePath()
    ctx.restoreGState()

    // 5. Luminous rounded play-prism triangle suspended inside the glass
    let triH = size * 0.44
    let triW = triH * 0.88
    let offsetX = size * 0.035 // optical centering for play triangle
    let p1 = CGPoint(x: center.x - triW * 0.48 + offsetX, y: center.y + triH * 0.50)
    let p2 = CGPoint(x: center.x - triW * 0.48 + offsetX, y: center.y - triH * 0.50)
    let p3 = CGPoint(x: center.x + triW * 0.52 + offsetX, y: center.y)

    let triPath = CGMutablePath()
    let cr = size * 0.055
    triPath.move(to: CGPoint(x: (p1.x + p2.x) / 2, y: (p1.y + p2.y) / 2))
    triPath.addArc(tangent1End: p1, tangent2End: p3, radius: cr)
    triPath.addArc(tangent1End: p3, tangent2End: p2, radius: cr)
    triPath.addArc(tangent1End: p2, tangent2End: p1, radius: cr)
    triPath.closeSubpath()

    // Soft amber glow behind play prism
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.025), blur: size * 0.14, color: cgColor(0.98, 0.72, 0.24, 0.70))
    ctx.addPath(triPath)
    ctx.setFillColor(cgColor(0.96, 0.70, 0.26, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Faceted liquid-gold gradient inside play prism
    ctx.saveGState()
    ctx.addPath(triPath)
    ctx.clip()
    let triGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            cgColor(1.0, 0.90, 0.62, 1.0),
            cgColor(0.96, 0.70, 0.26, 1.0),
            cgColor(0.84, 0.49, 0.11, 1.0),
        ] as CFArray,
        locations: [0.0, 0.52, 1.0]
    )!
    ctx.drawLinearGradient(
        triGrad,
        start: CGPoint(x: center.x - triW * 0.2, y: center.y + triH * 0.5),
        end: CGPoint(x: center.x + triW * 0.3, y: center.y - triH * 0.5),
        options: []
    )
    // Upper facet highlight
    ctx.setFillColor(cgColor(1.0, 1.0, 1.0, 0.24))
    let facet = CGMutablePath()
    facet.move(to: p1)
    facet.addLine(to: p3)
    facet.addLine(to: CGPoint(x: p1.x, y: center.y + size * 0.02))
    facet.closeSubpath()
    ctx.addPath(facet)
    ctx.fillPath()
    ctx.restoreGState()
}

func drawWordmark(_ ctx: CGContext, width: CGFloat, centerY: CGFloat, fontSize: CGFloat, subtitle: String? = nil) {
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx

    let libreFont = NSFont.systemFont(ofSize: fontSize, weight: .bold)
    let tvFont = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
    let attrStr = NSMutableAttributedString()
    attrStr.append(NSAttributedString(string: "Libre", attributes: [
        .font: libreFont,
        .foregroundColor: NSColor(calibratedWhite: 0.98, alpha: 1.0),
        .kern: -fontSize * 0.025,
    ]))
    attrStr.append(NSAttributedString(string: "TV", attributes: [
        .font: tvFont,
        .foregroundColor: NSColor(calibratedRed: 0.96, green: 0.70, blue: 0.26, alpha: 1.0),
        .kern: -fontSize * 0.015,
    ]))

    let size = attrStr.size()
    let pt = NSPoint(x: (width - size.width) / 2.0, y: centerY - size.height / 2.0)

    let shadow = NSShadow()
    shadow.shadowColor = NSColor(calibratedWhite: 0.0, alpha: 0.65)
    shadow.shadowOffset = NSSize(width: 0, height: -fontSize * 0.05)
    shadow.shadowBlurRadius = fontSize * 0.18
    attrStr.addAttribute(.shadow, value: shadow, range: NSRange(location: 0, length: attrStr.length))
    attrStr.draw(at: pt)

    if let sub = subtitle {
        let subFont = NSFont.systemFont(ofSize: fontSize * 0.26, weight: .medium)
        let subAttr = NSAttributedString(string: sub, attributes: [
            .font: subFont,
            .foregroundColor: NSColor(calibratedWhite: 0.62, alpha: 1.0),
            .kern: fontSize * 0.06,
        ])
        let sSize = subAttr.size()
        subAttr.draw(at: NSPoint(x: (width - sSize.width) / 2.0, y: pt.y - sSize.height - fontSize * 0.22))
    }
    NSGraphicsContext.restoreGraphicsState()
}

func renderFocusIcon(width: Int, height: Int, outPath: String) throws {
    let ctx = makeContext(width: width, height: height)
    let w = CGFloat(width), h = CGFloat(height)
    let cs = CGColorSpaceCreateDeviceRGB()

    // Deep obsidian studio backdrop
    let bg = CGGradient(
        colorsSpace: cs,
        colors: [cgColor(0.08, 0.09, 0.13, 1.0), cgColor(0.03, 0.03, 0.05, 1.0)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(bg, start: CGPoint(x: w / 2, y: h), end: CGPoint(x: w / 2, y: 0), options: [])

    // Subtle studio top-center bloom
    drawRadialGlow(
        ctx,
        center: CGPoint(x: w / 2, y: h * 0.62),
        radius: max(w, h) * 0.62,
        inner: cgColor(0.96, 0.70, 0.26, 0.14),
        mid: cgColor(0.24, 0.28, 0.38, 0.08),
        outer: cgColor(0, 0, 0, 0)
    )

    // Generous safe zone for Roku tile cropping
    let emblemSize = min(w, h) * 0.45
    drawGlassEmblem(ctx, center: CGPoint(x: w / 2, y: h * 0.59), size: emblemSize)
    drawWordmark(ctx, width: w, centerY: h * 0.22, fontSize: min(w, h) * 0.145)

    try savePNG(ctx.makeImage()!, to: outPath)
}

func renderSideIcon(width: Int, height: Int, outPath: String) throws {
    let ctx = makeContext(width: width, height: height)
    let w = CGFloat(width), h = CGFloat(height)
    ctx.setFillColor(cgColor(0.04, 0.05, 0.07, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    drawGlassEmblem(ctx, center: CGPoint(x: w / 2, y: h / 2), size: min(w, h) * 0.76)
    try savePNG(ctx.makeImage()!, to: outPath)
}

func renderSplash(width: Int, height: Int, outPath: String) throws {
    let ctx = makeContext(width: width, height: height)
    let w = CGFloat(width), h = CGFloat(height)

    // Cinema pure black outer edge fading to subtle obsidian-amber center bloom
    ctx.setFillColor(cgColor(0.0, 0.0, 0.0, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

    drawRadialGlow(
        ctx,
        center: CGPoint(x: w / 2, y: h * 0.54),
        radius: w * 0.42,
        inner: cgColor(0.96, 0.70, 0.26, 0.15),
        mid: cgColor(0.14, 0.16, 0.22, 0.12),
        outer: cgColor(0.0, 0.0, 0.0, 0.0)
    )

    let emblemSize = h * 0.30
    drawGlassEmblem(ctx, center: CGPoint(x: w / 2, y: h * 0.59), size: emblemSize)
    drawWordmark(ctx, width: w, centerY: h * 0.34, fontSize: h * 0.095, subtitle: "FREE  ·  OPEN SOURCE  ·  TV")

    try savePNG(ctx.makeImage()!, to: outPath)
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "images"
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let focusSizes: [(String, Int, Int)] = [
    ("mm_icon_focus_fhd.png", 540, 405),
    ("mm_icon_focus_hd.png", 290, 218),
    ("mm_icon_focus_sd.png", 214, 144),
]
for (name, w, h) in focusSizes {
    try renderFocusIcon(width: w, height: h, outPath: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name) (\(w)x\(h))")
}

let sideSizes: [(String, Int, Int)] = [
    ("mm_icon_side_hd.png", 108, 69),
    ("mm_icon_side_sd.png", 80, 46),
]
for (name, w, h) in sideSizes {
    try renderSideIcon(width: w, height: h, outPath: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name) (\(w)x\(h))")
}

let splashSizes: [(String, Int, Int)] = [
    ("splash_fhd.png", 1920, 1080),
    ("splash_hd.png", 1280, 720),
    ("splash_sd.png", 720, 480),
]
for (name, w, h) in splashSizes {
    try renderSplash(width: w, height: h, outPath: "\(outDir)/\(name)")
    print("rendered \(outDir)/\(name) (\(w)x\(h))")
}
