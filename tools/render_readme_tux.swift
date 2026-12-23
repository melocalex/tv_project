import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Renders 5 clean, borderless flat 2D vector Tux-on-a-sofa illustrations for READMEs:
//   docs/assets/opensofa_hero.png
//   docs/assets/tux_popcorn.png
//   docs/assets/tux_phone.png
//   docs/assets/tux_sleep.png
//   docs/assets/tux_builder.png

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
        throw NSError(domain: "ReadmeTux", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) { throw NSError(domain: "ReadmeTux", code: 2) }
}

func makeFlippedCtx(_ w: Int, _ h: Int) -> CGContext {
    let ctx = CGContext(
        data: nil, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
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

func drawText(_ ctx: CGContext, _ text: String, at pt: CGPoint, size: CGFloat, weight: NSFont.Weight = .bold, color: NSColor = .white, h: CGFloat, centerX: Bool = false) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: h)
    ctx.scaleBy(x: 1, y: -1)
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    let attr = NSAttributedString(string: text, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
    ])
    let sz = attr.size()
    let x = centerX ? pt.x - sz.width / 2.0 : pt.x
    let y = h - pt.y - sz.height
    attr.draw(at: NSPoint(x: x, y: y))
    NSGraphicsContext.restoreGraphicsState()
    ctx.restoreGState()
}

func drawBackdrop(_ ctx: CGContext, w: CGFloat, h: CGFloat, c1: UInt32, c2: UInt32, corner: CGFloat = 28) {
    ctx.setFillColor(hex(0x060914))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let card = rr(0, 0, w, h, corner)
    ctx.saveGState()
    ctx.addPath(card)
    ctx.clip()
    linearGrad(ctx, from: CGPoint(x: 0, y: 0), to: CGPoint(x: w, y: h),
               colors: [hex(0x0D1426), hex(0x080B16), hex(0x100B20)], locs: [0.0, 0.55, 1.0])
    radialGlow(ctx, center: CGPoint(x: w * 0.22, y: h * 0.35), radius: max(w, h) * 0.55,
               colors: [hex(c1, 0.24), col(0, 0, 0, 0)], locs: [0, 1])
    radialGlow(ctx, center: CGPoint(x: w * 0.80, y: h * 0.65), radius: max(w, h) * 0.55,
               colors: [hex(c2, 0.24), col(0, 0, 0, 0)], locs: [0, 1])
}

// Reusable flat borderless Tux sitting on a sleek sofa inside square box (ox, oy, s)
func drawTuxScene(_ ctx: CGContext, ox: CGFloat, oy: CGFloat, s: CGFloat, prop: String) {
    func px(_ u: CGFloat) -> CGFloat { ox + u * s }
    func py(_ v: CGFloat) -> CGFloat { oy + v * s }

    // Floor shadow
    radialGlow(ctx, center: CGPoint(x: px(0.50), y: py(0.83)), radius: s * 0.42,
               colors: [col(0, 0, 0, 0.50), col(0, 0, 0, 0)], locs: [0, 1])

    // Legs
    ctx.setFillColor(hex(0x141A2C))
    ctx.addPath(rr(px(0.17), py(0.785), s * 0.048, s * 0.045, s * 0.014))
    ctx.addPath(rr(px(0.782), py(0.785), s * 0.048, s * 0.045, s * 0.014))
    ctx.fillPath()

    // Backrest cushions
    for x in [0.155, 0.505] as [CGFloat] {
        let back = rr(px(x), py(0.415), s * 0.34, s * 0.255, s * 0.068)
        ctx.saveGState(); ctx.addPath(back); ctx.clip()
        linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.415)), to: CGPoint(x: px(0.5), y: py(0.67)),
                   colors: [hex(0x2E3D62), hex(0x1F2943)], locs: [0, 1])
        ctx.restoreGState()
    }
    ctx.setFillColor(hex(0x4C6494, 0.22))
    ctx.addPath(rr(px(0.185), py(0.425), s * 0.28, s * 0.020, s * 0.010))
    ctx.addPath(rr(px(0.535), py(0.425), s * 0.28, s * 0.020, s * 0.010))
    ctx.fillPath()

    // Seat & base
    let seat = rr(px(0.170), py(0.620), s * 0.660, s * 0.115, s * 0.042)
    ctx.saveGState(); ctx.addPath(seat); ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.620)), to: CGPoint(x: px(0.5), y: py(0.735)),
               colors: [hex(0x364770), hex(0x263252)], locs: [0, 1])
    ctx.restoreGState()

    let base = rr(px(0.140), py(0.705), s * 0.720, s * 0.090, s * 0.032)
    ctx.saveGState(); ctx.addPath(base); ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.705)), to: CGPoint(x: px(0.5), y: py(0.795)),
               colors: [hex(0x1E2842), hex(0x171F35)], locs: [0, 1])
    ctx.restoreGState()

    // Armrests
    for x in [0.085, 0.793] as [CGFloat] {
        let arm = rr(px(x), py(0.515), s * 0.122, s * 0.280, s * 0.056)
        ctx.saveGState(); ctx.addPath(arm); ctx.clip()
        linearGrad(ctx, from: CGPoint(x: px(0.5), y: py(0.515)), to: CGPoint(x: px(0.5), y: py(0.795)),
                   colors: [hex(0x324268), hex(0x1C253D)], locs: [0, 1])
        ctx.restoreGState()
    }

    // Contact shadow behind Tux
    radialGlow(ctx, center: CGPoint(x: px(0.50), y: py(0.52)), radius: s * 0.24,
               colors: [col(0, 0, 0, 0.42), col(0, 0, 0, 0)], locs: [0, 1])

    // Flippers
    let flipL = CGMutablePath()
    flipL.move(to: CGPoint(x: px(0.355), y: py(0.425)))
    flipL.addQuadCurve(to: CGPoint(x: px(0.165), y: py(0.505)), control: CGPoint(x: px(0.245), y: py(0.425)))
    flipL.addQuadCurve(to: CGPoint(x: px(0.200), y: py(0.542)), control: CGPoint(x: px(0.145), y: py(0.540)))
    flipL.addQuadCurve(to: CGPoint(x: px(0.355), y: py(0.495)), control: CGPoint(x: px(0.285), y: py(0.540)))
    flipL.closeSubpath()

    let flipR = CGMutablePath()
    if prop == "phone" || prop == "remote" {
        // Right flipper raised playfully holding prop
        flipR.move(to: CGPoint(x: px(0.640), y: py(0.435)))
        flipR.addQuadCurve(to: CGPoint(x: px(0.825), y: py(0.405)), control: CGPoint(x: px(0.745), y: py(0.390)))
        flipR.addQuadCurve(to: CGPoint(x: px(0.815), y: py(0.455)), control: CGPoint(x: px(0.855), y: py(0.440)))
        flipR.addQuadCurve(to: CGPoint(x: px(0.645), y: py(0.498)), control: CGPoint(x: px(0.725), y: py(0.510)))
        flipR.closeSubpath()
    } else {
        flipR.move(to: CGPoint(x: px(0.645), y: py(0.425)))
        flipR.addQuadCurve(to: CGPoint(x: px(0.835), y: py(0.505)), control: CGPoint(x: px(0.755), y: py(0.425)))
        flipR.addQuadCurve(to: CGPoint(x: px(0.800), y: py(0.542)), control: CGPoint(x: px(0.855), y: py(0.540)))
        flipR.addQuadCurve(to: CGPoint(x: px(0.645), y: py(0.495)), control: CGPoint(x: px(0.715), y: py(0.540)))
        flipR.closeSubpath()
    }
    ctx.setFillColor(hex(0x0B0E17))
    ctx.addPath(flipL); ctx.fillPath()
    ctx.addPath(flipR); ctx.fillPath()

    // Body
    let body = CGMutablePath()
    body.move(to: CGPoint(x: px(0.50), y: py(0.140)))
    body.addCurve(to: CGPoint(x: px(0.658), y: py(0.335)), control1: CGPoint(x: px(0.612), y: py(0.140)), control2: CGPoint(x: px(0.652), y: py(0.228)))
    body.addCurve(to: CGPoint(x: px(0.708), y: py(0.605)), control1: CGPoint(x: px(0.668), y: py(0.428)), control2: CGPoint(x: px(0.718), y: py(0.515)))
    body.addCurve(to: CGPoint(x: px(0.50), y: py(0.725)), control1: CGPoint(x: px(0.695), y: py(0.698)), control2: CGPoint(x: px(0.612), y: py(0.725)))
    body.addCurve(to: CGPoint(x: px(0.292), y: py(0.605)), control1: CGPoint(x: px(0.388), y: py(0.725)), control2: CGPoint(x: px(0.305), y: py(0.698)))
    body.addCurve(to: CGPoint(x: px(0.342), y: py(0.335)), control1: CGPoint(x: px(0.282), y: py(0.515)), control2: CGPoint(x: px(0.332), y: py(0.428)))
    body.addCurve(to: CGPoint(x: px(0.50), y: py(0.140)), control1: CGPoint(x: px(0.348), y: py(0.228)), control2: CGPoint(x: px(0.388), y: py(0.140)))
    body.closeSubpath()
    ctx.saveGState(); ctx.addPath(body); ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.30), y: py(0.14)), to: CGPoint(x: px(0.70), y: py(0.72)),
               colors: [hex(0x141A2A), hex(0x0B0E17)], locs: [0, 1])
    ctx.restoreGState()

    // White belly
    let belly = CGMutablePath()
    belly.move(to: CGPoint(x: px(0.50), y: py(0.375)))
    belly.addCurve(to: CGPoint(x: px(0.635), y: py(0.518)), control1: CGPoint(x: px(0.602), y: py(0.375)), control2: CGPoint(x: px(0.650), y: py(0.440)))
    belly.addCurve(to: CGPoint(x: px(0.50), y: py(0.698)), control1: CGPoint(x: px(0.625), y: py(0.628)), control2: CGPoint(x: px(0.570), y: py(0.698)))
    belly.addCurve(to: CGPoint(x: px(0.365), y: py(0.518)), control1: CGPoint(x: px(0.430), y: py(0.698)), control2: CGPoint(x: px(0.375), y: py(0.628)))
    belly.addCurve(to: CGPoint(x: px(0.50), y: py(0.375)), control1: CGPoint(x: px(0.350), y: py(0.440)), control2: CGPoint(x: px(0.398), y: py(0.375)))
    belly.closeSubpath()
    ctx.saveGState(); ctx.addPath(belly); ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.50), y: py(0.375)), to: CGPoint(x: px(0.50), y: py(0.698)),
               colors: [hex(0xFFFFFF), hex(0xE8EEF8)], locs: [0, 1])
    ctx.restoreGState()

    // Play button on belly
    let pTop = CGPoint(x: px(0.456), y: py(0.464))
    let pTip = CGPoint(x: px(0.578), y: py(0.535))
    let pBot = CGPoint(x: px(0.456), y: py(0.606))
    let playPath = CGMutablePath()
    playPath.move(to: CGPoint(x: (pTop.x + pBot.x) / 2, y: (pTop.y + pBot.y) / 2))
    playPath.addArc(tangent1End: pTop, tangent2End: pTip, radius: s * 0.018)
    playPath.addArc(tangent1End: pTip, tangent2End: pBot, radius: s * 0.018)
    playPath.addArc(tangent1End: pBot, tangent2End: pTop, radius: s * 0.018)
    playPath.closeSubpath()
    ctx.saveGState(); ctx.addPath(playPath); ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.44), y: py(0.53)), to: CGPoint(x: px(0.58), y: py(0.53)),
               colors: [hex(0x00D8FF), hex(0x3B82F6), hex(0x9333EA)], locs: [0.0, 0.52, 1.0])
    ctx.restoreGState()

    // Feet
    for (cx, rot) in [(0.402, CGFloat(-0.20)), (0.598, CGFloat(0.20))] {
        ctx.saveGState()
        ctx.translateBy(x: px(cx), y: py(0.696))
        ctx.rotate(by: rot)
        let foot = rr(-s * 0.068, -s * 0.036, s * 0.136, s * 0.072, s * 0.034)
        ctx.addPath(foot); ctx.clip()
        linearGrad(ctx, from: CGPoint(x: 0, y: -s * 0.036), to: CGPoint(x: 0, y: s * 0.036),
                   colors: [hex(0xFFBC38), hex(0xF58A16)], locs: [0, 1])
        ctx.restoreGState()
    }

    // Beak
    let beak = CGMutablePath()
    beak.move(to: CGPoint(x: px(0.50), y: py(0.308)))
    beak.addQuadCurve(to: CGPoint(x: px(0.574), y: py(0.348)), control: CGPoint(x: px(0.556), y: py(0.312)))
    beak.addQuadCurve(to: CGPoint(x: px(0.50), y: py(0.386)), control: CGPoint(x: px(0.552), y: py(0.382)))
    beak.addQuadCurve(to: CGPoint(x: px(0.426), y: py(0.348)), control: CGPoint(x: px(0.448), y: py(0.382)))
    beak.addQuadCurve(to: CGPoint(x: px(0.50), y: py(0.308)), control: CGPoint(x: px(0.444), y: py(0.312)))
    beak.closeSubpath()
    ctx.saveGState(); ctx.addPath(beak); ctx.clip()
    linearGrad(ctx, from: CGPoint(x: px(0.50), y: py(0.308)), to: CGPoint(x: px(0.50), y: py(0.386)),
               colors: [hex(0xFFC244), hex(0xF58E18)], locs: [0, 1])
    ctx.restoreGState()

    // Eyes
    ctx.setStrokeColor(hex(0xFFFFFF))
    ctx.setLineCap(.round)
    for (exL, exR) in [(0.392, 0.456), (0.544, 0.608)] as [(CGFloat, CGFloat)] {
        let mid = (exL + exR) / 2.0
        let eye = CGMutablePath()
        if prop == "sleep" {
            ctx.setLineWidth(s * 0.020)
            eye.move(to: CGPoint(x: px(exL), y: py(0.278)))
            eye.addQuadCurve(to: CGPoint(x: px(exR), y: py(0.278)), control: CGPoint(x: px(mid), y: py(0.296)))
        } else {
            ctx.setLineWidth(s * 0.025)
            eye.move(to: CGPoint(x: px(exL), y: py(0.280)))
            eye.addQuadCurve(to: CGPoint(x: px(exR), y: py(0.280)), control: CGPoint(x: px(mid), y: py(0.220)))
        }
        ctx.addPath(eye); ctx.strokePath()
    }

    // Scene props!
    if prop == "remote" {
        // Sleek tiny remote in Tux's flipper
        ctx.saveGState()
        ctx.translateBy(x: px(0.845), y: py(0.385))
        ctx.rotate(by: 0.30)
        ctx.setFillColor(hex(0x1E263B))
        ctx.addPath(rr(-s * 0.036, -s * 0.082, s * 0.072, s * 0.164, s * 0.022)); ctx.fillPath()
        ctx.setFillColor(hex(0x00D8FF))
        ctx.fillEllipse(in: CGRect(x: -s * 0.018, y: -s * 0.045, width: s * 0.036, height: s * 0.036))
        ctx.setFillColor(hex(0xF59E0B))
        ctx.fillEllipse(in: CGRect(x: -s * 0.012, y: s * 0.015, width: s * 0.024, height: s * 0.024))
        ctx.restoreGState()
    } else if prop == "popcorn" {
        // Striped popcorn bucket beside Tux on the sofa armrest!
        ctx.saveGState()
        ctx.translateBy(x: px(0.165), y: py(0.495))
        ctx.rotate(by: -0.10)
        let bucket = rr(-s * 0.075, -s * 0.06, s * 0.15, s * 0.15, s * 0.020)
        ctx.addPath(bucket); ctx.setFillColor(hex(0xF43F5E)); ctx.fillPath()
        ctx.setFillColor(hex(0xFFFBEB))
        ctx.fill(CGRect(x: -s * 0.045, y: -s * 0.06, width: s * 0.026, height: s * 0.15))
        ctx.fill(CGRect(x: s * 0.019, y: -s * 0.06, width: s * 0.026, height: s * 0.15))
        // Fluffy popcorn puffs
        ctx.setFillColor(hex(0xFEF3C7))
        for (bx, by, br) in [(-0.045, -0.07, 0.036), (-0.008, -0.088, 0.042), (0.035, -0.072, 0.038), (0.06, -0.058, 0.028)] as [(CGFloat, CGFloat, CGFloat)] {
            ctx.fillEllipse(in: CGRect(x: s * (bx - br), y: s * (by - br), width: s * br * 2, height: s * br * 2))
        }
        ctx.restoreGState()
    } else if prop == "phone" {
        // Glowing smartphone with cyan cast waves
        ctx.saveGState()
        ctx.translateBy(x: px(0.845), y: py(0.365))
        ctx.rotate(by: 0.16)
        radialGlow(ctx, center: .zero, radius: s * 0.16, colors: [hex(0x00D8FF, 0.35), col(0, 0, 0, 0)], locs: [0, 1])
        ctx.setFillColor(hex(0x161D30))
        ctx.addPath(rr(-s * 0.052, -s * 0.095, s * 0.104, s * 0.190, s * 0.024)); ctx.fillPath()
        ctx.setFillColor(hex(0x00D8FF))
        ctx.addPath(rr(-s * 0.040, -s * 0.075, s * 0.080, s * 0.145, s * 0.014)); ctx.fillPath()
        ctx.restoreGState()
        // Cast arcs
        ctx.setStrokeColor(hex(0x00D8FF, 0.72))
        ctx.setLineWidth(s * 0.014)
        ctx.setLineCap(.round)
        for rad in [0.11, 0.165] as [CGFloat] {
            ctx.addArc(center: CGPoint(x: px(0.75), y: py(0.24)), radius: s * rad, startAngle: -0.9, endAngle: -0.15, clockwise: false)
            ctx.strokePath()
        }
    } else if prop == "sleep" {
        // Soft golden crescent moon (carved with true alpha via path!)
        ctx.saveGState()
        ctx.translateBy(x: px(0.84), y: py(0.14))
        let moon = CGMutablePath()
        moon.addArc(center: .zero, radius: s * 0.068, startAngle: 0.45, endAngle: 5.2, clockwise: false)
        moon.addQuadCurve(to: CGPoint(x: cos(0.45) * s * 0.068, y: sin(0.45) * s * 0.068), control: CGPoint(x: -s * 0.015, y: -s * 0.012))
        moon.closeSubpath()
        ctx.addPath(moon)
        ctx.setFillColor(hex(0xFCD34D))
        ctx.fillPath()
        ctx.restoreGState()
    } else if prop == "builder" {
        // Stylish minimalist teal glasses on Tux!
        ctx.setStrokeColor(hex(0x00D8FF))
        ctx.setLineWidth(s * 0.018)
        ctx.strokeEllipse(in: CGRect(x: px(0.376), y: py(0.228), width: s * 0.098, height: s * 0.072))
        ctx.strokeEllipse(in: CGRect(x: px(0.526), y: py(0.228), width: s * 0.098, height: s * 0.072))
        ctx.move(to: CGPoint(x: px(0.474), y: py(0.264)))
        ctx.addLine(to: CGPoint(x: px(0.526), y: py(0.264)))
        ctx.strokePath()
    }
}

let outDir = "docs/assets"
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

// 1. Hero Banner (1200x380)
do {
    let w = 1200, h = 380
    let ctx = makeFlippedCtx(w, h)
    drawBackdrop(ctx, w: CGFloat(w), h: CGFloat(h), c1: 0x00D8FF, c2: 0x8B5CF6, corner: 28)
    drawTuxScene(ctx, ox: 44, oy: 10, s: 356, prop: "remote")
    drawText(ctx, "Open", at: CGPoint(x: 448, y: 102), size: 96, weight: .heavy, color: .white, h: CGFloat(h))
    drawText(ctx, "Sofa", at: CGPoint(x: 706, y: 102), size: 96, weight: .bold, color: NSColor(calibratedRed: 0.12, green: 0.85, blue: 1.0, alpha: 1.0), h: CGFloat(h))
    drawText(ctx, "Kick back. Zero ads. Zero paywalls. Just your playlists.", at: CGPoint(x: 452, y: 218), size: 26, weight: .medium, color: NSColor(calibratedWhite: 0.88, alpha: 0.96), h: CGFloat(h))
    drawText(ctx, "FREE  ·  OPEN SOURCE (MIT)  ·  ROKU  ·  BRIGHTERSCRIPT  ·  5 LANGUAGES", at: CGPoint(x: 452, y: 264), size: 15, weight: .bold, color: NSColor(calibratedRed: 0.56, green: 0.72, blue: 0.95, alpha: 0.90), h: CGFloat(h))
    ctx.restoreGState()
    try savePNG(ctx.makeImage()!, to: "\(outDir)/opensofa_hero.png")
}

// 2. Four compact fun cards (360x240)
let cards: [(String, String, UInt32, UInt32, String)] = [
    ("tux_popcorn.png", "popcorn", 0xF43F5E, 0xF59E0B, "Movies & Catch-up"),
    ("tux_phone.png", "phone", 0x00D8FF, 0x3B82F6, "Phone Companion"),
    ("tux_sleep.png", "sleep", 0x8B5CF6, 0xFCD34D, "Night & Comfort"),
    ("tux_builder.png", "builder", 0x10B981, 0x00D8FF, "BrighterScript · MIT"),
]

for (fname, prop, c1, c2, caption) in cards {
    let w = 360, h = 240
    let ctx = makeFlippedCtx(w, h)
    drawBackdrop(ctx, w: CGFloat(w), h: CGFloat(h), c1: c1, c2: c2, corner: 24)
    drawTuxScene(ctx, ox: 82, oy: -4, s: 196, prop: prop)
    if prop == "sleep" {
        drawText(ctx, "zZz", at: CGPoint(x: 204, y: 42), size: 22, weight: .bold, color: NSColor(calibratedRed: 0.78, green: 0.84, blue: 1.0, alpha: 0.92), h: CGFloat(h))
    } else if prop == "builder" {
        drawText(ctx, "</>", at: CGPoint(x: 274, y: 26), size: 22, weight: .heavy, color: NSColor(calibratedRed: 0.06, green: 0.85, blue: 0.56, alpha: 0.95), h: CGFloat(h))
    }
    drawText(ctx, caption, at: CGPoint(x: 180, y: 192), size: 17, weight: .bold, color: NSColor(calibratedWhite: 0.95, alpha: 0.96), h: CGFloat(h), centerX: true)
    ctx.restoreGState()
    try savePNG(ctx.makeImage()!, to: "\(outDir)/\(fname)")
}
print("rendered all 5 OpenSofa README Tux illustrations!")
