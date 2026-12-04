//
//  CowTextures.swift
//  Cow Pack 🐄
//

import AppKit
import CoreGraphics

/// Every surface the cow needs is drawn at launch, so the app ships without any image files.
enum CowTextures {

    enum Palette {
        static let hide = NSColor(srgbRed: 0.972, green: 0.965, blue: 0.945, alpha: 1)
        static let patch = NSColor(srgbRed: 0.106, green: 0.098, blue: 0.114, alpha: 1)
    }

    /// The white hide with a handful of soft black patches on it.
    static func hide() -> CGImage? {
        draw(size: CGSize(width: 512, height: 512)) { context in
            context.setFillColor(Palette.hide.cgColor)
            context.fill(CGRect(x: 0, y: 0, width: 512, height: 512))
            context.setFillColor(Palette.patch.cgColor)
            for patch in patches {
                context.addEllipse(in: patch)
                context.fillPath()
            }
        }
    }

    /// A soft round blob used as the cow's contact shadow on the desktop.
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

    // MARK: - Drawing

    private static let patches: [CGRect] = [
        CGRect(x: 22, y: 26, width: 186, height: 148),
        CGRect(x: 122, y: 108, width: 148, height: 132),
        CGRect(x: 302, y: 12, width: 196, height: 128),
        CGRect(x: 322, y: 118, width: 176, height: 158),
        CGRect(x: 42, y: 246, width: 128, height: 98),
        CGRect(x: 252, y: 292, width: 168, height: 108)
    ]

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
