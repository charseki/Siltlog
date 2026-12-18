import AppKit
import Foundation

private struct RNG {
    var state: UInt64
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}

private func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
}

private func savePNG(_ rep: NSBitmapImageRep, to path: String) {
    guard let png = rep.representation(using: .png, properties: [:]) else {
        print("PNG 编码失败")
        exit(1)
    }
    do {
        try png.write(to: URL(fileURLWithPath: path))
    } catch {
        print("写入失败: \(error)")
        exit(1)
    }
}

private func render(pixels: Int, draw: (CGContext) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw(NSGraphicsContext.current!.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

private func drawAppIcon(_ ctx: CGContext) {

    // 标准 macOS 图标几何：1024 画布 / 824 主体 / 100 留白 / 圆角 185.4
    let margin: CGFloat = 100
    let bodySize: CGFloat = 824
    let radius: CGFloat = 185.4
    let bodyRect = CGRect(x: margin, y: margin, width: bodySize, height: bodySize)
    let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    let colorSpace = CGColorSpaceCreateDeviceRGB()

    // 外部投影
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(gray: 0, alpha: 0.35))
    ctx.setFillColor(rgb(0.06, 0.11, 0.15).cgColor)
    ctx.addPath(bodyPath)
    ctx.fillPath()
    ctx.restoreGState()

    // 主体内容（在 1024 设计坐标里绘制）
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    ctx.translateBy(x: margin, y: margin)
    ctx.scaleBy(x: bodySize / 1024, y: bodySize / 1024)

    // 背景：柔和石板蓝渐变
    let bg = CGGradient(
        colorsSpace: colorSpace,
        colors: [rgb(0.25, 0.37, 0.47).cgColor, rgb(0.10, 0.16, 0.21).cgColor] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        bg,
        start: CGPoint(x: 260, y: 1024),
        end: CGPoint(x: 780, y: 0),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // 背景左上柔光（很轻，避免出现可见圆边）
    let glow = CGGradient(
        colorsSpace: colorSpace,
        colors: [CGColor(gray: 1, alpha: 0.05), CGColor(gray: 1, alpha: 0.0)] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        glow,
        start: CGPoint(x: 220, y: 900),
        end: CGPoint(x: 640, y: 460),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // 日志本封面（暖沙色）
    let bookRect = CGRect(x: 252, y: 176, width: 520, height: 672)
    let bookRadius: CGFloat = 46
    let bookPath = CGPath(roundedRect: bookRect, cornerWidth: bookRadius, cornerHeight: bookRadius, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(gray: 0, alpha: 0.35))
    ctx.setFillColor(rgb(0.90, 0.82, 0.66).cgColor)
    ctx.addPath(bookPath)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(bookPath)
    ctx.clip()

    let sand = CGGradient(
        colorsSpace: colorSpace,
        colors: [rgb(0.97, 0.93, 0.84).cgColor, rgb(0.87, 0.77, 0.57).cgColor] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        sand,
        start: CGPoint(x: 512, y: 848),
        end: CGPoint(x: 512, y: 176),
        options: []
    )

    // 书脊：左侧稍深的沙色条 + 装订线 + 装订孔
    let spineX: CGFloat = 338
    ctx.setFillColor(rgb(0.80, 0.66, 0.44, 0.55).cgColor)
    ctx.fill(CGRect(x: 252, y: 176, width: spineX - 252, height: 672))

    ctx.setStrokeColor(rgb(0.20, 0.30, 0.38, 0.40).cgColor)
    ctx.setLineWidth(4)
    ctx.move(to: CGPoint(x: spineX, y: 188))
    ctx.addLine(to: CGPoint(x: spineX, y: 836))
    ctx.strokePath()

    ctx.setFillColor(rgb(0.20, 0.30, 0.38, 0.55).cgColor)
    for y: CGFloat in [292, 512, 732] {
        ctx.fill(CGRect(x: 278, y: y - 6, width: 40, height: 12))
    }

    // 页面沉积层：细线 + 细小颗粒，越往下越密（沉积感）
    let pageLeft: CGFloat = spineX + 30
    let pageRight: CGFloat = 744
    var rng = RNG(state: 20261218)
    let layers = 9
    for i in 0..<layers {
        let frac = CGFloat(i) / CGFloat(layers - 1)          // 0 = 顶部
        let baseY: CGFloat = 760 - frac * 520                 // 760 → 240
        let amp: CGFloat = 3 + frac * 5
        let freq: CGFloat = 1.2 + frac * 0.8
        let phase = CGFloat(i) * 0.85
        let alpha: CGFloat = 0.42 + frac * 0.28

        // 细线
        let line = CGMutablePath()
        var first = true
        for x in stride(from: pageLeft, through: pageRight, by: 6) {
            let t = (x - pageLeft) / (pageRight - pageLeft)
            let y = baseY + amp * sin(2 * .pi * freq * t + phase)
            if first {
                line.move(to: CGPoint(x: x, y: y))
                first = false
            } else {
                line.addLine(to: CGPoint(x: x, y: y))
            }
        }
        ctx.setStrokeColor(rgb(0.22, 0.33, 0.43, alpha).cgColor)
        ctx.setLineWidth(3.2)
        ctx.setLineCap(.round)
        ctx.addPath(line)
        ctx.strokePath()

        // 颗粒：沿层线散布，越往下越多
        let count = 10 + i * 5
        for _ in 0..<count {
            let t = CGFloat(rng.next())
            let x = pageLeft + t * (pageRight - pageLeft)
            let wave = baseY + amp * sin(2 * .pi * freq * t + phase)
            let offset = (CGFloat(rng.next()) - 0.35) * (16 + frac * 16)
            let y = wave + offset
            let r = 1.4 + CGFloat(rng.next()) * (2.0 + frac * 2.2)
            let warm = rng.next() > 0.42
            let dotColor = warm
                ? rgb(0.72, 0.56, 0.33, 0.55 + CGFloat(rng.next()) * 0.3)
                : rgb(0.22, 0.33, 0.43, 0.35 + CGFloat(rng.next()) * 0.3)
            ctx.setFillColor(dotColor.cgColor)
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
    }

    ctx.restoreGState()   // 结束书本裁剪

    // 封面顶部柔光
    ctx.saveGState()
    ctx.addPath(bookPath)
    ctx.clip()
    let sheen = CGGradient(
        colorsSpace: colorSpace,
        colors: [CGColor(gray: 1, alpha: 0.18), CGColor(gray: 1, alpha: 0.0)] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        sheen,
        start: CGPoint(x: 512, y: 848),
        end: CGPoint(x: 512, y: 610),
        options: []
    )
    ctx.restoreGState()

    // 背景顶部高光
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    let highlight = CGGradient(
        colorsSpace: colorSpace,
        colors: [CGColor(gray: 1, alpha: 0.10), CGColor(gray: 1, alpha: 0.0)] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        highlight,
        start: CGPoint(x: 512, y: 1024),
        end: CGPoint(x: 512, y: 620),
        options: []
    )
    ctx.restoreGState()

    // 退出主体裁剪/变换，回到 1024 画布坐标
    ctx.restoreGState()

    // 外缘内描边
    let inset: CGFloat = 1
    ctx.addPath(CGPath(
        roundedRect: bodyRect.insetBy(dx: inset, dy: inset),
        cornerWidth: radius - inset,
        cornerHeight: radius - inset,
        transform: nil
    ))
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.12))
    ctx.setLineWidth(2)
    ctx.strokePath()
}

private func drawMenuIcon(_ ctx: CGContext) {
    ctx.clear(CGRect(x: 0, y: 0, width: 44, height: 44))
    ctx.setStrokeColor(NSColor.black.cgColor)
    ctx.setLineWidth(3)
    ctx.setLineCap(.round)

    // 三条沉积纹
    for i in 0..<3 {
        let y = 30 - CGFloat(i) * 7
        let amplitude: CGFloat = 3
        let frequency: CGFloat = 1.4 + CGFloat(i) * 0.5
        let phase = CGFloat(i) * 0.9
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 6, y: y + amplitude * sin(phase)))
        for x in stride(from: CGFloat(6), through: 38, by: 2) {
            path.addLine(to: CGPoint(x: x, y: y + amplitude * sin(2 * .pi * frequency * (x - 6) / 32 + phase)))
        }
        ctx.addPath(path)
        ctx.strokePath()
    }

    // 颗粒
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillEllipse(in: CGRect(x: 20, y: 7, width: 4, height: 4))
    ctx.fillEllipse(in: CGRect(x: 13, y: 12, width: 3, height: 3))
    ctx.fillEllipse(in: CGRect(x: 27, y: 13, width: 3, height: 3))
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

savePNG(render(pixels: 1024, draw: drawAppIcon), to: outDir + "/icon_1024.png")
savePNG(render(pixels: 44, draw: drawMenuIcon), to: outDir + "/menu_icon.png")
print("icon generated in \(outDir)")
