#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Programmatic Mac OS X Aqua Graphite-Glass App Icon & DMG Background Generator

func renderIcon(pixels: Int, points: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: points, height: points)

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let s = CGFloat(points)
    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let bodyPath = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // 1. Soft drop shadow
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.02), blur: s * 0.045, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    cg.addPath(bodyPath)
    cg.setFillColor(NSColor(calibratedRed: 0.25, green: 0.28, blue: 0.32, alpha: 1).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // 2. Clip to rounded Aqua squircle
    cg.saveGState()
    cg.addPath(bodyPath)
    cg.clip()

    // Core Aqua Graphite-Mercury Gel Gradient (rich top, deep center, luminous bottom caustic)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let gelColors: [CGColor] = [
        NSColor(calibratedRed: 0.48, green: 0.52, blue: 0.58, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.28, green: 0.32, blue: 0.37, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.20, green: 0.24, blue: 0.29, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.56, green: 0.62, blue: 0.69, alpha: 1).cgColor
    ]
    let gelLocations: [CGFloat] = [0.0, 0.42, 0.62, 1.0]
    let gelGradient = CGGradient(colorsSpace: colorSpace, colors: gelColors as CFArray, locations: gelLocations)!
    cg.drawLinearGradient(
        gelGradient,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.minY),
        options: []
    )

    // Subtle Aqua horizontal pinstripe sheen
    cg.setFillColor(NSColor.white.withAlphaComponent(0.035).cgColor)
    let step = max(2.0, s / 64.0)
    var y = rect.minY
    while y < rect.maxY {
        cg.fill(CGRect(x: rect.minX, y: y, width: rect.width, height: step * 0.45))
        y += step
    }

    // Bottom internal caustic radial glow
    let causticColors = [
        NSColor(calibratedRed: 0.78, green: 0.88, blue: 0.96, alpha: 0.42).cgColor,
        NSColor.clear.cgColor
    ] as CFArray
    let causticGradient = CGGradient(colorsSpace: colorSpace, colors: causticColors, locations: [0, 1])!
    cg.drawRadialGradient(
        causticGradient,
        startCenter: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.08),
        startRadius: 0,
        endCenter: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.08),
        endRadius: rect.width * 0.58,
        options: []
    )

    // 3. Signature Aqua Upper Glass Specular Crescent
    let glossRect = CGRect(
        x: rect.minX - rect.width * 0.12,
        y: rect.midY + rect.height * 0.03,
        width: rect.width * 1.24,
        height: rect.height * 0.58
    )
    let glossPath = CGPath(ellipseIn: glossRect, transform: nil)
    cg.saveGState()
    cg.addPath(glossPath)
    cg.clip()
    let glossColors = [
        NSColor.white.withAlphaComponent(0.68).cgColor,
        NSColor.white.withAlphaComponent(0.10).cgColor
    ] as CFArray
    let glossGradient = CGGradient(colorsSpace: colorSpace, colors: glossColors, locations: [0, 1])!
    cg.drawLinearGradient(
        glossGradient,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.midY),
        options: []
    )
    cg.restoreGState()

    // 4. Crisp Embossed Clipboard Symbol
    let boardW = rect.width * 0.46
    let boardH = rect.height * 0.54
    let boardRect = CGRect(
        x: rect.midX - boardW / 2,
        y: rect.midY - boardH / 2 - rect.height * 0.02,
        width: boardW,
        height: boardH
    )
    let boardPath = CGPath(roundedRect: boardRect, cornerWidth: s * 0.055, cornerHeight: s * 0.055, transform: nil)

    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.03, color: NSColor.black.withAlphaComponent(0.42).cgColor)
    cg.addPath(boardPath)
    cg.setFillColor(NSColor(calibratedWhite: 0.97, alpha: 0.96).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Subtle paper lines on clipboard
    let lineColor = NSColor(calibratedRed: 0.34, green: 0.38, blue: 0.44, alpha: 0.48).cgColor
    cg.setFillColor(lineColor)
    let lineH = max(1.5, s * 0.024)
    for idx in 0..<3 {
        let lw = idx == 2 ? boardW * 0.44 : boardW * 0.64
        let ly = boardRect.maxY - boardH * (0.34 + CGFloat(idx) * 0.18)
        let lr = CGRect(x: boardRect.minX + boardW * 0.18, y: ly, width: lw, height: lineH)
        cg.addPath(CGPath(roundedRect: lr, cornerWidth: lineH / 2, cornerHeight: lineH / 2, transform: nil))
        cg.fillPath()
    }

    // Metallic Aqua Clipboard Clasp at Top
    let clipW = boardW * 0.46
    let clipH = boardH * 0.17
    let clipRect = CGRect(
        x: rect.midX - clipW / 2,
        y: boardRect.maxY - clipH * 0.48,
        width: clipW,
        height: clipH
    )
    let clipPath = CGPath(roundedRect: clipRect, cornerWidth: clipH * 0.45, cornerHeight: clipH * 0.45, transform: nil)
    cg.saveGState()
    cg.addPath(clipPath)
    cg.clip()
    let clipColors = [
        NSColor(calibratedRed: 0.88, green: 0.91, blue: 0.95, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.56, green: 0.61, blue: 0.67, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.82, green: 0.86, blue: 0.90, alpha: 1).cgColor
    ] as CFArray
    let clipGrad = CGGradient(colorsSpace: colorSpace, colors: clipColors, locations: [0, 0.55, 1])!
    cg.drawLinearGradient(
        clipGrad,
        start: CGPoint(x: clipRect.midX, y: clipRect.maxY),
        end: CGPoint(x: clipRect.midX, y: clipRect.minY),
        options: []
    )
    cg.restoreGState()
    cg.addPath(clipPath)
    cg.setStrokeColor(NSColor.black.withAlphaComponent(0.30).cgColor)
    cg.setLineWidth(max(1, s * 0.008))
    cg.strokePath()

    // Small glowing jade lock dot on bottom-right of board
    let dotR = s * 0.055
    let dotRect = CGRect(x: boardRect.maxX - dotR * 1.45, y: boardRect.minY + dotR * 0.45, width: dotR, height: dotR)
    cg.saveGState()
    cg.addEllipse(in: dotRect)
    cg.clip()
    let gemColors = [
        NSColor(calibratedRed: 0.12, green: 0.60, blue: 0.49, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.28, green: 0.82, blue: 0.68, alpha: 1).cgColor
    ] as CFArray
    let gemGrad = CGGradient(colorsSpace: colorSpace, colors: gemColors, locations: [0, 1])!
    cg.drawLinearGradient(gemGrad, start: CGPoint(x: dotRect.midX, y: dotRect.maxY), end: CGPoint(x: dotRect.midX, y: dotRect.minY), options: [])
    cg.restoreGState()

    cg.restoreGState()

    // 5. Outer glass bezel stroke
    cg.addPath(bodyPath)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.38).cgColor)
    cg.setLineWidth(max(1, s * 0.014))
    cg.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func renderDMGBackground(outputPath: String) throws {
    let width = 620
    let height = 400
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: width, height: height)

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let cs = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(calibratedRed: 0.94, green: 0.95, blue: 0.96, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.86, green: 0.88, blue: 0.91, alpha: 1).cgColor
    ] as CFArray
    let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0, 1])!
    cg.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: CGFloat(height)), end: CGPoint(x: 0, y: 0), options: [])

    // Classic Aqua horizontal pinstripes
    cg.setFillColor(NSColor.black.withAlphaComponent(0.032).cgColor)
    var y: CGFloat = 0
    while y < CGFloat(height) {
        cg.fill(CGRect(x: 0, y: y, width: CGFloat(width), height: 1.5))
        y += 4
    }

    // Center glossy arrow pill
    let arrowAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 34, weight: .light),
        .foregroundColor: NSColor(calibratedRed: 0.34, green: 0.38, blue: 0.44, alpha: 0.72)
    ]
    let arrow = NSAttributedString(string: "→", attributes: arrowAttrs)
    arrow.draw(at: NSPoint(x: 294, y: 196))

    // Title & instructions
    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 20, weight: .semibold),
        .foregroundColor: NSColor(calibratedRed: 0.16, green: 0.19, blue: 0.23, alpha: 0.92)
    ]
    let title = NSAttributedString(string: "iFanPaste", attributes: titleAttrs)
    let titleSize = title.size()
    title.draw(at: NSPoint(x: (CGFloat(width) - titleSize.width) / 2, y: 344))

    let subAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
        .foregroundColor: NSColor(calibratedRed: 0.32, green: 0.36, blue: 0.42, alpha: 0.85)
    ]
    let subtitle = NSAttributedString(string: "Drag iFanPaste into Applications to install", attributes: subAttrs)
    let subSize = subtitle.size()
    subtitle.draw(at: NSPoint(x: (CGFloat(width) - subSize.width) / 2, y: 46))

    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 2)
    }
    try png.write(to: URL(fileURLWithPath: outputPath))
}

let args = CommandLine.arguments
if args.count >= 3 && args[1] == "--dmg-bg" {
    try renderDMGBackground(outputPath: args[2])
    print("Generated DMG background: \(args[2])")
    exit(0)
}

guard args.count >= 2 else {
    fputs("Usage: generate-icon.swift <output.icns> | --dmg-bg <output.png>\n", stderr)
    exit(1)
}

let outputICNS = args[1]
let outputURL = URL(fileURLWithPath: outputICNS)

// Standard macOS ICNS PNG chunk types (native since OS X 10.7+)
let icnsEntries: [(fourCC: String, pixels: Int, points: Int)] = [
    ("icp4", 16, 16),
    ("ic11", 32, 16),
    ("icp5", 32, 32),
    ("ic12", 64, 32),
    ("ic07", 128, 128),
    ("ic13", 256, 128),
    ("ic08", 256, 256),
    ("ic14", 512, 256),
    ("ic09", 512, 512),
    ("ic10", 1024, 512)
]

func bigEndianUInt32(_ value: UInt32) -> Data {
    var be = value.bigEndian
    return Data(bytes: &be, count: 4)
}

var body = Data()
for entry in icnsEntries {
    let rep = renderIcon(pixels: entry.pixels, points: entry.points)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode PNG for \(entry.fourCC)\n", stderr)
        exit(1)
    }
    body.append(Data(entry.fourCC.utf8))
    body.append(bigEndianUInt32(UInt32(8 + png.count)))
    body.append(png)
}

var icnsData = Data()
icnsData.append(Data("icns".utf8))
icnsData.append(bigEndianUInt32(UInt32(8 + body.count)))
icnsData.append(body)

try FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
try icnsData.write(to: outputURL, options: [.atomic])
print("Generated AppIcon: \(outputICNS) (\(icnsData.count) bytes)")
