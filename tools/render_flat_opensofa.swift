import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Renders OpenSofa's clean, borderless flat 2D vector Tux-on-a-sofa brand kit:
//   - No chunky neon outlines; crisp solid flat shapes + subtle tonal depth.
//   - Pixel-exact blink patches (open / half / closed) for 60fps SceneGraph animation.

func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

func hex(_ v: UInt32, _ a: CGFloat = 1.0) -> CGColor {
    col(CGFloat((v >> 16) & 0xFF) / 255.0,
        CGFloat((v >> 8) & 0xFF) / 255.0,
        CGFloat(v & 0xFF) / 255.0,
        a)
}

func savePNG(_ image: CGImage, to path: String) throws {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "FlatBrand", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) { throw NSError(domain: "FlatBrand", code: 2) }
}

func saveJPEG(_ image: CGImage, to path: String, quality: CGFloat = 0.86) throws {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw NSError(domain: "FlatBrand", code: 3)
    }
    let opts: [CFString: Any] = [
        kCGImageDestinationLossyCompressionQuality: quality,
        kCGImageDestinationOptimizeColorForSharing: true,
    ]
    CGImageDestinationAddImage(dest, image, opts as CFDictionary)
    if !CGImageDestinationFinalize(dest) { throw NSError(domain: "FlatBrand", code: 4) }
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

func makeFlippedCtx(_ w: Int, _ h: Int, opaque: Bool = false) -> CGContext {
    let ctx = makeCtx(w, h, opaque: opaque)
    ctx.translateBy(x: 0, y: CGFloat(h))
    ctx.scaleBy(x: 1, y: -1)
    return ctx
}

func radialGlow(_ ctx: CGContext, center: CGPoint, radius: CGFloat, colors: [CGColor], locs: [CGFloat]) {
    let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: locs)!
    ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [.drawsAfterEndLocation])
}

func linearGrad(_ ctx: CGContext, from p0: CGPoint, to p1: CGPoint, colors: [CGColor], locs: [CGFloat]) {
    let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: locs)!
    ctx.drawLinearGradient(g, start: p0, end: p1, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
}

// Clean borderless flat 2D Tux relaxing on a sleek modern sofa (top-down coords inside `box`).
func drawFlatOpenSofaIcon(_ ctx: CGContext, box: CGRect, eyeState: String = "open", drawCard: Bool = true) {
    let s = min(box.width, box.height)
    let ox = box.minX
    let oy = box.minY
    func px(_ u: CGFloat) -> CGFloat { ox + u * s }
    func py(_ v: CGFloat) -> CGFloat { oy + v * s }

    let sq = rr(px(0), py(0), s, s, s * 0.225)
    ctx.saveGState()
    if drawCard {
        ctx.addPath(sq)
        ctx.clip()
        // Smooth subtle dark slate-navy card surface (no harsh outline!)
        linearGrad(ctx, from: CGPoint(x: px(0.1), y: py(0)), to: CGPoint(x: px(0.9), y: py(1)),
                   colors: [hex(0x101729), hex(0x0B0F1C)], locs: [0.0, 1.0])
        // Subtle atmospheric cyan/violet glow (very soft, zero borders)
        radialGlow(ctx, center: CGPoint(x: px(0.24), y: py(0.32)), radius: s * 0.65,
                   colors: [hex(0x00D8FF, 0.16), hex(0x00D8FF, 0.0)], locs: [0, 1])
        radialGlow(ctx, center: CGPoint(x: px(0.78), y: py(0.68)), radius: s * 0.65,
                   colors: [hex(0x8B5CF6, 0.16), hex(0x8B5CF6, 0.0)], locs: [0, 1])
    }

    // 1. Soft floor shadow under sofa
    radialGlow(ctx, center: CGPoint(x: px(0.50), y: py(0.825)), radius: s * 0.42,
               colors: [col(0, 0, 0, 0.48), col(0, 0, 0, 0)], locs: [0, 1])

    // 2. Sofa short wooden/dark legs
    ctx.setFillColor(hex(0x151B2D))
    ctx.addPath(rr(px(0.175), py(0.785), s * 0.048, s * 0.045, s * 0.014))
    ctx.addPath(rr(px(0.777), py(0.785), s * 0.048, s * 0.045, s * 0.014))
    ctx.fillPath()

    // 3. Sofa backrest — pure solid flat slate-blue cushions (NO borders!)
    let backL = rr(px(0.155), py(0.415), s * 0.340, s * 0.255, s * 0.068)
    let backR = rr(px(0.505), py(0.415), s * 0.340, s * 0.255, s * 0.068)
    for c in [backL, backR] {
        ctx.saveGState()
        ctx.addPath(c)
        ctx.clip()
        linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.415)), to: CGPoint(x: px(0.5), y: py(0.67)),
                   colors: [hex(0x2D3B5E), hex(0x1F2943)], locs: [0, 1])
        ctx.restoreGState()
    }

    // Subtle top sheen on backrest cushions (gives crisp readability with zero stroke)
    ctx.saveGState()
    ctx.setFillColor(hex(0x4C6494, 0.22))
    ctx.addPath(rr(px(0.185), py(0.425), s * 0.28, s * 0.022, s * 0.011))
    ctx.addPath(rr(px(0.535), py(0.425), s * 0.28, s * 0.022, s * 0.011))
    ctx.fillPath()
    ctx.restoreGState()

    // 4. Sofa seat cushion & base deck (solid flat tones!)
    let seat = rr(px(0.170), py(0.620), s * 0.660, s * 0.115, s * 0.042)
    ctx.saveGState()
    ctx.addPath(seat)
    ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.620)), to: CGPoint(x: px(0.5), y: py(0.735)),
               colors: [hex(0x364770), hex(0x263252)], locs: [0, 1])
    ctx.restoreGState()

    let base = rr(px(0.140), py(0.705), s * 0.720, s * 0.090, s * 0.032)
    ctx.saveGState()
    ctx.addPath(base)
    ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.705)), to: CGPoint(x: px(0.5), y: py(0.795)),
               colors: [hex(0x1E2842), hex(0x171F35)], locs: [0, 1])
    ctx.restoreGState()

    // Center cushion crease line (ultra-thin subtle shadow, not a border)
    ctx.setFillColor(hex(0x12192A, 0.55))
    ctx.addPath(rr(px(0.496), py(0.630), s * 0.008, s * 0.075, s * 0.004))
    ctx.fillPath()

    // 5. Plush rounded sofa armrests (solid flat tone, zero border!)
    let armL = rr(px(0.085), py(0.515), s * 0.122, s * 0.280, s * 0.056)
    let armR = rr(px(0.793), py(0.515), s * 0.122, s * 0.280, s * 0.056)
    for arm in [armL, armR] {
        ctx.saveGState()
        ctx.addPath(arm)
        ctx.clip()
        linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.515)), to: CGPoint(x: px(0.5), y: py(0.795)),
                   colors: [hex(0x324268), hex(0x1C253D)], locs: [0, 1])
        ctx.restoreGState()
    }

    // 6. Subtle soft contact shadow behind Tux on sofa backrest
    radialGlow(ctx, center: CGPoint(x: px(0.50), y: py(0.52)), radius: s * 0.24,
               colors: [col(0, 0, 0, 0.42), col(0, 0, 0, 0)], locs: [0, 1])

    // 7. Flat 2D Tux flippers lounging across the backrest cushions
    let flipL = CGMutablePath()
    flipL.move(to: CGPoint(x: px(0.355), y: py(0.425)))
    flipL.addQuadCurve(to: CGPoint(x: px(0.165), y: py(0.505)), control: CGPoint(x: px(0.245), y: py(0.425)))
    flipL.addQuadCurve(to: CGPoint(x: px(0.200), y: py(0.542)), control: CGPoint(x: px(0.145), y: py(0.540)))
    flipL.addQuadCurve(to: CGPoint(x: px(0.355), y: py(0.495)), control: CGPoint(x: px(0.285), y: py(0.540)))
    flipL.closeSubpath()

    let flipR = CGMutablePath()
    flipR.move(to: CGPoint(x: px(0.645), y: py(0.425)))
    flipR.addQuadCurve(to: CGPoint(x: px(0.835), y: py(0.505)), control: CGPoint(x: px(0.755), y: py(0.425)))
    flipR.addQuadCurve(to: CGPoint(x: px(0.800), y: py(0.542)), control: CGPoint(x: px(0.855), y: py(0.540)))
    flipR.addQuadCurve(to: CGPoint(x: px(0.645), y: py(0.495)), control: CGPoint(x: px(0.715), y: py(0.540)))
    flipR.closeSubpath()

    ctx.setFillColor(hex(0x0B0E17))
    ctx.addPath(flipL); ctx.fillPath()
    ctx.addPath(flipR); ctx.fillPath()

    // 8. Clean solid flat 2D Tux body silhouette (zero fat outline!)
    let body = CGMutablePath()
    body.move(to: CGPoint(x: px(0.50), y: py(0.140)))
    body.addCurve(to: CGPoint(x: px(0.658), y: py(0.335)), control1: CGPoint(x: px(0.612), y: py(0.140)), control2: CGPoint(x: px(0.652), y: py(0.228)))
    body.addCurve(to: CGPoint(x: px(0.708), y: py(0.605)), control1: CGPoint(x: px(0.668), y: py(0.428)), control2: CGPoint(x: px(0.718), y: py(0.515)))
    body.addCurve(to: CGPoint(x: px(0.50), y: py(0.725)), control1: CGPoint(x: px(0.695), y: py(0.698)), control2: CGPoint(x: px(0.612), y: py(0.725)))
    body.addCurve(to: CGPoint(x: px(0.292), y: py(0.605)), control1: CGPoint(x: px(0.388), y: py(0.725)), control2: CGPoint(x: px(0.305), y: py(0.698)))
    body.addCurve(to: CGPoint(x: px(0.342), y: py(0.335)), control1: CGPoint(x: px(0.282), y: py(0.515)), control2: CGPoint(x: px(0.332), y: py(0.428)))
    body.addCurve(to: CGPoint(x: px(0.50), y: py(0.140)), control1: CGPoint(x: px(0.348), y: py(0.228)), control2: CGPoint(x: px(0.388), y: py(0.140)))
    body.closeSubpath()

    ctx.saveGState()
    ctx.addPath(body)
    ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.30), y: py(0.14)), to: CGPoint(x: px(0.70), y: py(0.72)),
               colors: [hex(0x141A2A), hex(0x0B0E17)], locs: [0.0, 1.0])
    ctx.restoreGState()

    // 9. Crisp flat white belly (clean smooth penguin chest curve)
    let belly = CGMutablePath()
    belly.move(to: CGPoint(x: px(0.50), y: py(0.375)))
    belly.addCurve(to: CGPoint(x: px(0.635), y: py(0.518)), control1: CGPoint(x: px(0.602), y: py(0.375)), control2: CGPoint(x: px(0.650), y: py(0.440)))
    belly.addCurve(to: CGPoint(x: px(0.50), y: py(0.698)), control1: CGPoint(x: px(0.625), y: py(0.628)), control2: CGPoint(x: px(0.570), y: py(0.698)))
    belly.addCurve(to: CGPoint(x: px(0.365), y: py(0.518)), control1: CGPoint(x: px(0.430), y: py(0.698)), control2: CGPoint(x: px(0.375), y: py(0.628)))
    belly.addCurve(to: CGPoint(x: px(0.50), y: py(0.375)), control1: CGPoint(x: px(0.350), y: py(0.440)), control2: CGPoint(x: px(0.398), y: py(0.375)))
    belly.closeSubpath()

    ctx.saveGState()
    ctx.addPath(belly)
    ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.50), y: py(0.375)), to: CGPoint(x: px(0.50), y: py(0.698)),
               colors: [hex(0xFFFFFF), hex(0xE8EEF8)], locs: [0.0, 1.0])
    ctx.restoreGState()

    // 10. Crisp solid cyan -> blue -> violet rounded play button
    let pTop = CGPoint(x: px(0.456), y: py(0.464))
    let pTip = CGPoint(x: px(0.578), y: py(0.535))
    let pBot = CGPoint(x: px(0.456), y: py(0.606))
    let playPath = CGMutablePath()
    playPath.move(to: CGPoint(x: (pTop.x + pBot.x) / 2, y: (pTop.y + pBot.y) / 2))
    playPath.addArc(tangent1End: pTop, tangent2End: pTip, radius: s * 0.018)
    playPath.addArc(tangent1End: pTip, tangent2End: pBot, radius: s * 0.018)
    playPath.addArc(tangent1End: pBot, tangent2End: pTop, radius: s * 0.018)
    playPath.closeSubpath()

    ctx.saveGState()
    ctx.addPath(playPath)
    ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.44), y: py(0.53)), to: CGPoint(x: px(0.58), y: py(0.53)),
               colors: [hex(0x00D8FF), hex(0x3B82F6), hex(0x9333EA)], locs: [0.0, 0.52, 1.0])
    ctx.restoreGState()

    // 11. Flat warm orange feet tucked cleanly on the sofa seat
    for (cx, rot) in [(0.402, CGFloat(-0.20)), (0.598, CGFloat(0.20))] {
        ctx.saveGState()
        ctx.translateBy(x: px(cx), y: py(0.696))
        ctx.rotate(by: rot)
        let foot = rr(-s * 0.068, -s * 0.036, s * 0.136, s * 0.072, s * 0.034)
        ctx.addPath(foot)
        ctx.clip()
        linearGrad(ctx, from: CGPoint(x: 0, y: -s * 0.036), to: CGPoint(x: 0, y: s * 0.036),
                   colors: [hex(0xFFBC38), hex(0xF58A16)], locs: [0, 1])
        ctx.restoreGState()
    }

    // 12. Flat golden-orange rounded beak
    let beak = CGMutablePath()
    beak.move(to: CGPoint(x: px(0.50), y: py(0.308)))
    beak.addQuadCurve(to: CGPoint(x: px(0.574), y: py(0.348)), control: CGPoint(x: px(0.556), y: py(0.312)))
    beak.addQuadCurve(to: CGPoint(x: px(0.50), y: py(0.386)), control: CGPoint(x: px(0.552), y: py(0.382)))
    beak.addQuadCurve(to: CGPoint(x: px(0.426), y: py(0.348)), control: CGPoint(x: px(0.448), y: py(0.382)))
    beak.addQuadCurve(to: CGPoint(x: px(0.50), y: py(0.308)), control: CGPoint(x: px(0.444), y: py(0.312)))
    beak.closeSubpath()
    ctx.saveGState()
    ctx.addPath(beak)
    ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.50), y: py(0.308)), to: CGPoint(x: px(0.50), y: py(0.386)),
               colors: [hex(0xFFC244), hex(0xF58E18)], locs: [0, 1])
    ctx.restoreGState()

    // 13. Expressive flat white happy eyes (exact 3 blink frames)
    ctx.setStrokeColor(hex(0xFFFFFF))
    ctx.setLineCap(.round)
    for (exL, exR) in [(0.392, 0.456), (0.544, 0.608)] {
        let mid = (exL + exR) / 2.0
        let eye = CGMutablePath()
        if eyeState == "open" {
            ctx.setLineWidth(s * 0.025)
            eye.move(to: CGPoint(x: px(exL), y: py(0.280)))
            eye.addQuadCurve(to: CGPoint(x: px(exR), y: py(0.280)), control: CGPoint(x: px(mid), y: py(0.220)))
        } else if eyeState == "half" {
            ctx.setLineWidth(s * 0.022)
            eye.move(to: CGPoint(x: px(exL), y: py(0.280)))
            eye.addQuadCurve(to: CGPoint(x: px(exR), y: py(0.280)), control: CGPoint(x: px(mid), y: py(0.256)))
        } else {
            ctx.setLineWidth(s * 0.020)
            eye.move(to: CGPoint(x: px(exL), y: py(0.278)))
            eye.addQuadCurve(to: CGPoint(x: px(exR), y: py(0.278)), control: CGPoint(x: px(mid), y: py(0.292)))
        }
        ctx.addPath(eye)
        ctx.strokePath()
    }

    ctx.restoreGState()
}

// Clean, subtle ambient glow backdrop (no clunky diagonal bars!)
func drawCleanBackdrop(_ ctx: CGContext, w: CGFloat, h: CGFloat) {
    linearGrad(ctx, from: CGPoint(x: 0, y: h), to: CGPoint(x: w, y: 0),
               colors: [hex(0x070C1A), hex(0x060812), hex(0x0D071A)], locs: [0.0, 0.52, 1.0])
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    radialGlow(ctx, center: CGPoint(x: w * 0.30, y: h * 0.60), radius: max(w, h) * 0.52,
               colors: [hex(0x00D8FF, 0.24), col(0, 0, 0, 0)], locs: [0, 1])
    radialGlow(ctx, center: CGPoint(x: w * 0.72, y: h * 0.45), radius: max(w, h) * 0.52,
               colors: [hex(0x8B5CF6, 0.24), col(0, 0, 0, 0)], locs: [0, 1])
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
        .foregroundColor: NSColor(calibratedRed: 0.12, green: 0.85, blue: 1.0, alpha: 1.0),
        .kern: -fontSize * 0.015,
    ]))
    let sz = attr.size()
    let pt = NSPoint(x: (width - sz.width) / 2.0, y: centerY - sz.height / 2.0)
    attr.draw(at: pt)
    if let sub = subtitle {
        let subAttr = NSAttributedString(string: sub, attributes: [
            .font: NSFont.systemFont(ofSize: fontSize * 0.24, weight: .semibold),
            .foregroundColor: NSColor(calibratedWhite: 0.82, alpha: 0.90),
            .kern: fontSize * 0.07,
        ])
        let sSz = subAttr.size()
        subAttr.draw(at: NSPoint(x: (width - sSz.width) / 2.0, y: pt.y - sSz.height - fontSize * 0.22))
    }
    NSGraphicsContext.restoreGraphicsState()
}

func renderEmblem(size: Int = 320, iconSize: CGFloat = 264, eyeState: String, withShadow: Bool = true) -> CGImage {
    let ctx = makeFlippedCtx(size, size)
    let pad = (CGFloat(size) - iconSize) / 2.0
    if withShadow {
        let sq = rr(pad, pad, iconSize, iconSize, iconSize * 0.225)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: iconSize * 0.04), blur: iconSize * 0.11, color: col(0, 0, 0, 0.58))
        ctx.addPath(sq)
        ctx.setFillColor(hex(0x0B0F1C))
        ctx.fillPath()
        ctx.restoreGState()
    }
    drawFlatOpenSofaIcon(ctx, box: CGRect(x: pad, y: pad, width: iconSize, height: iconSize), eyeState: eyeState, drawCard: true)
    return ctx.makeImage()!
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "images"
let masterOut = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "assets/brand/opensofa_flat_master.png"
let previewStripOut = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : ""

try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
try FileManager.default.createDirectory(atPath: (masterOut as NSString).deletingLastPathComponent, withIntermediateDirectories: true)

// 1. Master 1024x1024 PNG (flat, edge-to-edge)
let mCtx = makeFlippedCtx(1024, 1024, opaque: true)
linearGrad(mCtx, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 1024, y: 1024),
           colors: [hex(0x101729), hex(0x0B0F1C)], locs: [0, 1])
drawFlatOpenSofaIcon(mCtx, box: CGRect(x: 0, y: 0, width: 1024, height: 1024), eyeState: "open", drawCard: false)
try savePNG(mCtx.makeImage()!, to: masterOut)

// 2. Store icons (opaque RGB PNG — Tux drawn clean & borderless directly over backdrop)
for (name, w, h) in [("mm_icon_focus_fhd.png", 540, 405), ("mm_icon_focus_hd.png", 290, 218), ("mm_icon_focus_sd.png", 214, 144)] {
    let ctx = makeCtx(w, h, opaque: true)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawCleanBackdrop(ctx, w: wf, h: hf)
    let eSz = min(wf, hf) * 0.62
    let em = renderEmblem(size: Int(round(eSz * 1.24)), iconSize: eSz, eyeState: "open")
    ctx.draw(em, in: CGRect(x: wf * 0.5 - CGFloat(em.width) / 2.0, y: hf * 0.61 - CGFloat(em.height) / 2.0, width: CGFloat(em.width), height: CGFloat(em.height)))
    drawWordmark(ctx, width: wf, centerY: hf * 0.16, fontSize: min(wf, hf) * 0.15)
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(name)")
}

for (name, w, h) in [("mm_icon_side_hd.png", 108, 69), ("mm_icon_side_sd.png", 80, 46)] {
    let ctx = makeCtx(w, h, opaque: true)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawCleanBackdrop(ctx, w: wf, h: hf)
    let eSz = min(wf, hf) * 0.92
    let em = renderEmblem(size: Int(round(eSz * 1.18)), iconSize: eSz, eyeState: "open", withShadow: false)
    ctx.draw(em, in: CGRect(x: wf * 0.5 - CGFloat(em.width) / 2.0, y: hf * 0.5 - CGFloat(em.height) / 2.0, width: CGFloat(em.width), height: CGFloat(em.height)))
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(name)")
}

// 3. Splashes (clean JPEG — Tux sits cleanly on the open backdrop, NO nested card box!)
for (name, w, h) in [("splash_fhd.jpg", 1920, 1080), ("splash_hd.jpg", 1280, 720), ("splash_sd.jpg", 720, 480)] {
    let ctx = makeCtx(w, h, opaque: true)
    let wf = CGFloat(w), hf = CGFloat(h)
    drawCleanBackdrop(ctx, w: wf, h: hf)
    let eSz = hf * 0.44
    let em = renderEmblem(size: Int(round(eSz * 1.24)), iconSize: eSz, eyeState: "open")
    ctx.draw(em, in: CGRect(x: wf * 0.5 - CGFloat(em.width) / 2.0, y: hf * 0.61 - CGFloat(em.height) / 2.0, width: CGFloat(em.width), height: CGFloat(em.height)))
    drawWordmark(ctx, width: wf, centerY: hf * 0.28, fontSize: hf * 0.105, subtitle: "FREE  ·  OPEN SOURCE  ·  TV")
    try saveJPEG(ctx.makeImage()!, to: "\(outDir)/\(name)", quality: 0.86)
}

// 4. Intro emblem (320x320) + pixel-exact blink patches [116, 86, 88, 30]
let emOpen = renderEmblem(size: 320, iconSize: 248, eyeState: "open")
let emHalf = renderEmblem(size: 320, iconSize: 248, eyeState: "half")
let emClosed = renderEmblem(size: 320, iconSize: 248, eyeState: "closed")
try savePNG(emOpen, to: "\(outDir)/intro_emblem.png")

let patchRect = CGRect(x: 116, y: 84, width: 88, height: 30)
if let pHalf = emHalf.cropping(to: patchRect), let pClosed = emClosed.cropping(to: patchRect) {
    try savePNG(pHalf, to: "\(outDir)/intro_eyes_half.png")
    try savePNG(pClosed, to: "\(outDir)/intro_eyes_closed.png")
}

if !previewStripOut.isEmpty {
    let strip = makeCtx(960, 320, opaque: true)
    strip.setFillColor(hex(0x070B16))
    strip.fill(CGRect(x: 0, y: 0, width: 960, height: 320))
    strip.draw(emOpen, in: CGRect(x: 0, y: 0, width: 320, height: 320))
    strip.draw(emHalf, in: CGRect(x: 320, y: 0, width: 320, height: 320))
    strip.draw(emClosed, in: CGRect(x: 640, y: 0, width: 320, height: 320))
    try savePNG(strip.makeImage()!, to: previewStripOut)
}

let aCtx = makeCtx(1280, 720, opaque: true)
drawCleanBackdrop(aCtx, w: 1280, h: 720)
try saveJPEG(aCtx.makeImage()!, to: "\(outDir)/intro_aurora.jpg", quality: 0.86)

let wCtx = makeCtx(520, 120)
drawWordmark(wCtx, width: 520, centerY: 64, fontSize: 76)
try savePNG(wCtx.makeImage()!, to: "\(outDir)/intro_wordmark.png")
print("rendered clean borderless flat OpenSofa brand kit")
