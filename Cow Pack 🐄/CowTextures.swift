//
//  CowTextures.swift
//  Cow Pack 🐄
//

import AppKit
import CoreGraphics

/// Every surface the cow needs is drawn at launch, so the app ships without any image files.
enum CowTextures {

    /// A chunky cartoon "Z" with a soft dark edge, so the sleep marks read on any desktop.
    static func sleepZ() -> CGImage? {
        draw(size: CGSize(width: 128, height: 160)) { context in
            let z = CGMutablePath()
            z.move(to: CGPoint(x: 30, y: 30))
            z.addLine(to: CGPoint(x: 98, y: 30))
            z.addLine(to: CGPoint(x: 30, y: 116))
            z.addLine(to: CGPoint(x: 98, y: 116))

            context.setLineJoin(.round)
            context.setLineCap(.round)
            context.addPath(z)
            context.setLineWidth(28)
            context.setStrokeColor(NSColor(white: 0.10, alpha: 0.45).cgColor)
            context.strokePath()

            context.addPath(z)
            context.setLineWidth(17)
            context.setStrokeColor(NSColor(white: 0.99, alpha: 0.97).cgColor)
            context.strokePath()
        }
    }

    /// A small name plate: her name in white on a dark, softly rounded tag.
    static func nameTag(_ name: String) -> CGImage? {
        let text = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        return draw(size: CGSize(width: 512, height: 128)) { context in
            let plate = CGPath(roundedRect: CGRect(x: 10, y: 26, width: 492, height: 78),
                               cornerWidth: 39, cornerHeight: 39, transform: nil)
            context.addPath(plate)
            context.setFillColor(NSColor(white: 0.10, alpha: 0.66).cgColor)
            context.fillPath()

            let font = NSFont.systemFont(ofSize: 46, weight: .semibold)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor(white: 0.98, alpha: 1)
            ]
            let string = NSAttributedString(string: text, attributes: attributes)
            let size = string.size()
            let graphics = NSGraphicsContext(cgContext: context, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphics
            string.draw(at: CGPoint(x: (512 - size.width) / 2, y: 64 - size.height / 2))
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    /// Grass pictures are drawn on a black background, so the picture itself is the mask: the
    /// dark gaps between the blades become transparent and the sunlit grass is left standing.
    static func grassCutout(_ image: CGImage) -> CGImage? {
        let width = min(1024, image.width)
        guard width > 0 else { return nil }
        let height = max(1, Int((Double(image.height) * Double(width) / Double(image.width)).rounded()))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil,
                                      width: width,
                                      height: height,
                                      bitsPerComponent: 8,
                                      bytesPerRow: width * 4,
                                      space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }

        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else { return nil }

        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
        for index in 0..<(width * height) {
            let pixel = index * 4
            let red = Double(pixels[pixel])
            let green = Double(pixels[pixel + 1])
            let blue = Double(pixels[pixel + 2])
            let luma = (0.2126 * red + 0.7152 * green + 0.0722 * blue) / 255

            // A soft edge, so the blades keep their antialiased outline rather than a hard cut.
            let alpha = min(1, max(0, (luma - 0.07) / 0.09))
            // Premultiplied, so the cut edge doesn't glow against the desktop.
            pixels[pixel] = UInt8((red * alpha).rounded())
            pixels[pixel + 1] = UInt8((green * alpha).rounded())
            pixels[pixel + 2] = UInt8((blue * alpha).rounded())
            pixels[pixel + 3] = UInt8((alpha * 255).rounded())
        }
        return context.makeImage()
    }

    /// A sky-to-ground gradient that SceneKit uses as a lighting environment, which is what
    /// gives the cow's materials a soft, believable sheen rather than flat shading.
    static func environment() -> CGImage? {
        draw(size: CGSize(width: 1024, height: 512)) { context in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space,
                                            colors: [NSColor(srgbRed: 0.98, green: 0.98, blue: 1.00, alpha: 1).cgColor,
                                                     NSColor(srgbRed: 0.87, green: 0.89, blue: 0.93, alpha: 1).cgColor,
                                                     NSColor(srgbRed: 0.62, green: 0.66, blue: 0.62, alpha: 1).cgColor] as CFArray,
                                            locations: [0, 0.55, 1])
            else { return }
            context.drawLinearGradient(gradient,
                                       start: CGPoint(x: 0, y: 0),
                                       end: CGPoint(x: 0, y: 512),
                                       options: [])
        }
    }

    /// What she is saying, in a white bubble with a tail pointing down at her head.
    static func speechBubble(_ text: String) -> (image: CGImage, size: CGSize)? {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return nil }

        let font = NSFont.systemFont(ofSize: 38, weight: .medium)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 6
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(white: 0.10, alpha: 1),
            .paragraphStyle: paragraph
        ]
        let string = NSAttributedString(string: body, attributes: attributes)
        let limit: CGFloat = 460
        let measured = string.boundingRect(with: CGSize(width: limit, height: .greatestFiniteMagnitude),
                                           options: [.usesLineFragmentOrigin, .usesFontLeading])
        let textWidth = min(limit, ceil(measured.width))
        let textHeight = max(ceil(measured.height), 1)
        let padding: CGFloat = 30
        let tail: CGFloat = 26
        let size = CGSize(width: textWidth + padding * 2, height: textHeight + padding * 2 + tail)

        let image = draw(size: size) { context in
            let box = CGRect(x: 2, y: 2, width: size.width - 4, height: size.height - tail - 4)
            let path = CGMutablePath()
            path.addRoundedRect(in: box, cornerWidth: 28, cornerHeight: 28)
            let middle = size.width / 2
            path.move(to: CGPoint(x: middle - 22, y: box.maxY - 6))
            path.addLine(to: CGPoint(x: middle + 16, y: box.maxY - 6))
            path.addLine(to: CGPoint(x: middle - 4, y: size.height - 2))
            path.closeSubpath()

            context.addPath(path)
            context.setFillColor(NSColor(white: 0.99, alpha: 0.95).cgColor)
            context.fillPath()
            context.addPath(path)
            context.setStrokeColor(NSColor(white: 0.15, alpha: 0.14).cgColor)
            context.setLineWidth(2)
            context.strokePath()

            let graphics = NSGraphicsContext(cgContext: context, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphics
            string.draw(with: CGRect(x: padding, y: padding, width: textWidth, height: textHeight),
                        options: [.usesLineFragmentOrigin, .usesFontLeading])
            NSGraphicsContext.restoreGraphicsState()
        }

        return image.map { ($0, size) }
    }

    /// A soft round blob used as the cow's shadow on the desktop, when it is turned on.
    static func contactShadow() -> CGImage? {
        draw(size: CGSize(width: 256, height: 256)) { context in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let gradient = CGGradient(colorsSpace: space,
                                            colors: [NSColor(white: 0, alpha: 0.50).cgColor,
                                                     NSColor(white: 0, alpha: 0.26).cgColor,
                                                     NSColor(white: 0, alpha: 0).cgColor] as CFArray,
                                            locations: [0, 0.55, 1])
            else { return }
            let center = CGPoint(x: 128, y: 128)
            context.drawRadialGradient(gradient,
                                       startCenter: center, startRadius: 0,
                                       endCenter: center, endRadius: 126,
                                       options: [])
        }
    }

    /// Straw, for a bale of hay: a golden field of short strokes of it.
    static func hay() -> CGImage? {
        draw(size: CGSize(width: 256, height: 256)) { context in
            context.setFillColor(NSColor(srgbRed: 0.78, green: 0.63, blue: 0.24, alpha: 1).cgColor)
            context.fill(CGRect(x: 0, y: 0, width: 256, height: 256))

            context.setLineCap(.round)
            for _ in 0..<900 {
                let x = CGFloat.random(in: 0...256)
                let y = CGFloat.random(in: 0...256)
                let length = CGFloat.random(in: 9...28)
                let tilt = CGFloat.random(in: -0.45...0.45)
                context.setStrokeColor(NSColor(srgbRed: CGFloat.random(in: 0.70...0.95),
                                               green: CGFloat.random(in: 0.56...0.80),
                                               blue: CGFloat.random(in: 0.16...0.38),
                                               alpha: 0.85).cgColor)
                context.setLineWidth(CGFloat.random(in: 1...2.4))
                context.move(to: CGPoint(x: x, y: y))
                context.addLine(to: CGPoint(x: x + length * sin(tilt), y: y + length * cos(tilt)))
                context.strokePath()
            }
        }
    }

    // MARK: - Drawing

    private static func draw(size: CGSize, _ body: (CGContext) -> Void) -> CGImage? {
        let width = Int(size.width.rounded())
        let height = Int(size.height.rounded())
        guard width > 0, height > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil,
                                      width: width,
                                      height: height,
                                      bitsPerComponent: 8,
                                      bytesPerRow: 0,
                                      space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }

        context.setShouldAntialias(true)
        // Draw with the origin at the top left, which is how the images are laid out below.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        body(context)
        return context.makeImage()
    }
}
