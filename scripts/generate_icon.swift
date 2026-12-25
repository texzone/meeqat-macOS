#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

/// Renders Meeqat's Celestial Brass Astrolabe + Rub el Hizb + Champagne Gold Crescent macOS App Icon.
func renderIcon(size: Int, to url: URL) throws {
    let w = CGFloat(size)
    let h = CGFloat(size)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("Failed to create graphics context") }

    // macOS squircle-like rounded rect inset (10% padding standard for Big Sur+ icons)
    let inset = w * 0.08
    let iconRect = CGRect(x: inset, y: inset, width: w - inset * 2, height: h - inset * 2)
    let corner = iconRect.width * 0.225
    let clipPath = CGPath(roundedRect: iconRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.addPath(clipPath)
    ctx.clip()

    // Deep obsidian-to-plum gradient background (matching Android ic_launcher_background.xml)
    let bgColors = [
        CGColor(red: 7/255, green: 9/255, blue: 18/255, alpha: 1),
        CGColor(red: 21/255, green: 29/255, blue: 56/255, alpha: 1),
        CGColor(red: 46/255, green: 34/255, blue: 51/255, alpha: 1),
    ] as CFArray
    let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.65, 1.0])!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: iconRect.minX + iconRect.width * 0.1, y: iconRect.maxY),
        end: CGPoint(x: iconRect.maxX - iconRect.width * 0.1, y: iconRect.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // Subtle radial gold glow
    let glowColors = [
        CGColor(red: 223/255, green: 192/255, blue: 134/255, alpha: 0.20),
        CGColor(red: 223/255, green: 192/255, blue: 134/255, alpha: 0.0),
    ] as CFArray
    let glow = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0, 1])!
    let center = CGPoint(x: w / 2, y: h / 2)
    ctx.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center, endRadius: iconRect.width * 0.45, options: [])

    let scale = iconRect.width / 108.0
    let gold = CGColor(red: 223/255, green: 192/255, blue: 134/255, alpha: 1)
    let goldSoft = CGColor(red: 223/255, green: 192/255, blue: 134/255, alpha: 0.72)
    let goldFill = CGColor(red: 223/255, green: 192/255, blue: 134/255, alpha: 0.12)
    let crescentGold = CGColor(red: 244/255, green: 226/255, blue: 190/255, alpha: 1)

    // Outer astrolabe brass ring (radius 34 on 108 grid)
    let outerR = 34.0 * scale
    ctx.setStrokeColor(gold)
    ctx.setLineWidth(2.4 * scale)
    ctx.strokeEllipse(in: CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2))

    // 8-Pointed Rub el Hizb Girih Geometry (two overlapping rotated squares)
    let sqR = 26.5 * scale
    for rot in [0.0, Double.pi / 4.0] {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: rot)
        let sq = CGRect(x: -sqR / sqrt(2.0), y: -sqR / sqrt(2.0), width: sqR * sqrt(2.0), height: sqR * sqrt(2.0))
        ctx.setFillColor(goldFill)
        ctx.fill(sq)
        ctx.setStrokeColor(goldSoft)
        ctx.setLineWidth(1.6 * scale)
        ctx.stroke(sq)
        ctx.restoreGState()
    }

    // Inner Champagne Gold Crescent
    let cR = 14.5 * scale
    let cutR = 12.2 * scale
    ctx.saveGState()
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.setFillColor(crescentGold)
    ctx.fillEllipse(in: CGRect(x: center.x - cR, y: center.y - cR, width: cR * 2, height: cR * 2))
    ctx.setBlendMode(.clear)
    ctx.fillEllipse(in: CGRect(x: center.x + 5.2 * scale - cutR, y: center.y + 4.0 * scale - cutR, width: cutR * 2, height: cutR * 2))
    ctx.endTransparencyLayer()
    ctx.restoreGState()

    // Subtle brass bevel border
    ctx.addPath(clipPath)
    ctx.setStrokeColor(CGColor(red: 223/255, green: 192/255, blue: 134/255, alpha: 0.35))
    ctx.setLineWidth(max(1.5, w * 0.006))
    ctx.strokePath()
    ctx.restoreGState()

    guard let cgImg = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)
    else { fatalError("Failed to save PNG") }
    CGImageDestinationAddImage(dest, cgImg, nil)
    CGImageDestinationFinalize(dest)
}

func renderPNGData(size: Int) throws -> Data {
    let tmp = URL(fileURLWithPath: "/tmp/meeqat_icon_\(size)_\(UUID().uuidString).png")
    defer { try? FileManager.default.removeItem(at: tmp) }
    try renderIcon(size: size, to: tmp)
    return try Data(contentsOf: tmp)
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate_icon.swift <output.icns>\n", stderr)
    exit(1)
}
let outURL = URL(fileURLWithPath: args[1])
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

// Standard Apple PNG-embedded ICNS chunks (macOS 10.7 - macOS 27+)
let chunks: [(String, Int)] = [
    ("icp4", 16),
    ("ic11", 32),   // 16x16@2x
    ("icp5", 32),
    ("ic12", 64),   // 32x32@2x
    ("ic07", 128),
    ("ic13", 256),  // 128x128@2x
    ("ic08", 256),
    ("ic14", 512),  // 256x256@2x
    ("ic09", 512),
    ("ic10", 1024), // 512x512@2x
]

var body = Data()
for (ostype, px) in chunks {
    let png = try renderPNGData(size: px)
    body.append(contentsOf: ostype.utf8)
    var blockSize = UInt32(png.count + 8).bigEndian
    body.append(Data(bytes: &blockSize, count: 4))
    body.append(png)
}

var icns = Data("icns".utf8)
var totalSize = UInt32(body.count + 8).bigEndian
icns.append(Data(bytes: &totalSize, count: 4))
icns.append(body)
try icns.write(to: outURL, options: .atomic)
print("Generated \(outURL.path) (\(icns.count) bytes)")
