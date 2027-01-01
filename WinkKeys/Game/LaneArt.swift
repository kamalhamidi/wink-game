import UIKit

/// The drawings used by the falling-tile scene. Each is made once per layout, then reused.
enum LaneArt {
    static let corner: CGFloat = 16
    static let tileMargin: CGFloat = 16         // room around a tile for its shadow or glow
    static let keyLip: CGFloat = 22

    /// A piano key seen from above: ivory, with a shaded front edge.
    static func whiteKey(size: CGSize) -> UIImage {
        draw(size) { rect in
            let key = UIBezierPath(
                roundedRect: rect, byRoundingCorners: [.bottomLeft, .bottomRight],
                cornerRadii: CGSize(width: 22, height: 22))
            key.addClip()
            fill(rect, Palette.ui(.ivoryDark))
            Palette.ui(.ivory).setFill()
            UIBezierPath(
                roundedRect: rect.inset(by: UIEdgeInsets(top: 0, left: 0, bottom: keyLip, right: 0)),
                byRoundingCorners: [.bottomLeft, .bottomRight], cornerRadii: CGSize(width: 18, height: 18)).fill()
            fill(CGRect(x: 0, y: 0, width: 3, height: rect.height), UIColor.white.withAlphaComponent(0.7))
            fill(CGRect(x: rect.maxX - 3, y: 0, width: 3, height: rect.height), Palette.ui(.ink).withAlphaComponent(0.08))
        }
    }

    /// The recess a tile should sit in when it is time to wink.
    static func slot(size: CGSize) -> UIImage {
        draw(size) { rect in
            let shape = UIBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), cornerRadius: corner + 4)
            Palette.ui(.ink).withAlphaComponent(0.09).setFill()
            shape.fill()
            Palette.ui(.feltRed).setStroke()
            shape.lineWidth = 3
            shape.stroke()
        }
    }

    /// A black key, lacquered: a lit top face and a dark front edge.
    static func tile(size: CGSize) -> UIImage {
        withMargin(size) { rect, context in
            context.saveGState()
            context.setShadow(
                offset: CGSize(width: 0, height: 5), blur: 8, color: Palette.ui(.ink).withAlphaComponent(0.45).cgColor)
            Palette.ui(.ink).setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: corner).fill()
            context.restoreGState()

            let face = rect.inset(by: UIEdgeInsets(top: 5, left: 6, bottom: 15, right: 6))
            context.saveGState()
            UIBezierPath(roundedRect: face, cornerRadius: corner - 5).addClip()
            gradient(context, in: face, from: .white.withAlphaComponent(0.13), to: .white.withAlphaComponent(0.03))
            // One curved reflection, as on a polished piano lid.
            let shine = UIBezierPath()
            shine.move(to: CGPoint(x: face.minX, y: face.minY))
            shine.addLine(to: CGPoint(x: face.maxX, y: face.minY))
            shine.addLine(to: CGPoint(x: face.maxX, y: face.minY + face.height * 0.22))
            shine.addQuadCurve(
                to: CGPoint(x: face.minX, y: face.minY + face.height * 0.58),
                controlPoint: CGPoint(x: face.midX, y: face.minY + face.height * 0.24))
            shine.close()
            UIColor.white.withAlphaComponent(0.15).setFill()
            shine.fill()
            context.restoreGState()
        }
    }

    /// A flat tile in one color, for hits and losses.
    static func flatTile(size: CGSize, color: UIColor) -> UIImage {
        withMargin(size) { rect, _ in
            color.setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: corner).fill()
        }
    }

    /// The brass outline of the next tile, with a soft glow.
    static func outline(size: CGSize) -> UIImage {
        withMargin(size) { rect, context in
            context.setShadow(offset: .zero, blur: 12, color: Palette.ui(.brass).cgColor)
            Palette.ui(.brass).setStroke()
            let path = UIBezierPath(roundedRect: rect.insetBy(dx: -1, dy: -1), cornerRadius: corner + 1)
            path.lineWidth = 6
            path.stroke()
        }
    }

    static func spark() -> UIImage {
        draw(CGSize(width: 14, height: 14)) { rect in
            Palette.ui(.brass).setFill()
            UIBezierPath(ovalIn: rect).fill()
        }
    }

    /// The shadow that the rail throws on the keys.
    static func railShadow(size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { renderer in
            gradient(
                renderer.cgContext, in: CGRect(origin: .zero, size: size),
                from: Palette.ui(.ink).withAlphaComponent(0.38), to: Palette.ui(.ink).withAlphaComponent(0))
        }
    }

    private static func draw(_ size: CGSize, _ drawing: (CGRect) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in drawing(CGRect(origin: .zero, size: size)) }
    }

    private static func withMargin(_ size: CGSize, _ drawing: (CGRect, CGContext) -> Void) -> UIImage {
        let full = CGSize(width: size.width + tileMargin * 2, height: size.height + tileMargin * 2)
        return UIGraphicsImageRenderer(size: full).image {
            drawing(CGRect(origin: CGPoint(x: tileMargin, y: tileMargin), size: size), $0.cgContext)
        }
    }

    private static func fill(_ rect: CGRect, _ color: UIColor) {
        color.setFill()
        UIBezierPath(rect: rect).fill()
    }

    private static func gradient(_ context: CGContext, in rect: CGRect, from top: UIColor, to bottom: UIColor) {
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top.cgColor, bottom.cgColor] as CFArray,
            locations: [0, 1]) else { return }
        context.drawLinearGradient(
            gradient, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
    }
}
