import SpriteKit

/// What the falling tiles need from a game.
@MainActor
protocol LaneDriver: AnyObject {
    var engine: GameEngine { get }
    func tick(now: TimeInterval)
}

/// Draws the two lanes. The left lane is always on the left, in every language.
final class LaneScene: SKScene {
    private static let corner: CGFloat = 18

    weak var driver: (any LaneDriver)?

    private let board = SKNode()
    private var tileNodes: [Int: SKSpriteNode] = [:]
    private var drawn: [Int: GameEngine.TileState] = [:]
    private let outline = SKShapeNode()
    private var tileTexture: SKTexture?
    private var plainTexture: SKTexture?
    private var tileSize = CGSize.zero

    override init() {
        super.init(size: CGSize(width: 1, height: 1))
        scaleMode = .resizeFill
        backgroundColor = Palette.ui(.ivory)
        outline.strokeColor = Palette.ui(.brass)
        outline.fillColor = .clear
        outline.lineWidth = 5
        outline.zPosition = 3
        addChild(board)
        addChild(outline)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code only") }

    override func didChangeSize(_ oldSize: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        layOut()
    }

    override func update(_ currentTime: TimeInterval) {
        guard let driver else { return }
        let now = CACurrentMediaTime()
        driver.tick(now: now)
        draw(driver.engine, at: now)
    }

    private var hitLineY: CGFloat { size.height * (1 - Chart.hitLine) }

    private func layOut() {
        board.removeAllChildren()
        tileNodes.values.forEach { $0.removeFromParent() }
        tileNodes = [:]
        drawn = [:]

        let right = SKSpriteNode(
            color: Palette.ui(.ivoryDark), size: CGSize(width: size.width / 2, height: size.height))
        right.position = CGPoint(x: size.width * 0.75, y: size.height / 2)
        board.addChild(right)
        let line = SKSpriteNode(color: Palette.ui(.feltRed), size: CGSize(width: size.width, height: 4))
        line.position = CGPoint(x: size.width / 2, y: hitLineY)
        line.zPosition = 1
        board.addChild(line)

        tileSize = CGSize(width: size.width / 2 - 24, height: min(120, size.height * 0.19))
        tileTexture = SKTexture(image: Self.glossyTile(size: tileSize))
        plainTexture = SKTexture(image: Self.plainTile(size: tileSize))
        outline.path = CGPath(
            roundedRect: CGRect(
                x: -tileSize.width / 2, y: -tileSize.height / 2, width: tileSize.width, height: tileSize.height),
            cornerWidth: Self.corner, cornerHeight: Self.corner, transform: nil)
    }

    private func draw(_ engine: GameEngine, at now: TimeInterval) {
        let songTime = engine.songTime(at: now)
        outline.isHidden = true
        for tile in engine.chart.tiles {
            let progress = 1 - (tile.time - songTime) / tile.visibleLead     // 0 at the top, 1 on the line
            let y = size.height - CGFloat(progress) * (size.height - hitLineY)
            guard progress > -0.2, y > -tileSize.height else {
                tileNodes.removeValue(forKey: tile.id)?.removeFromParent()
                continue
            }
            let state = engine.states[tile.id]
            let node = tileNodes[tile.id] ?? makeNode(for: tile)
            if drawn[tile.id] != state {
                show(state, on: node)
                drawn[tile.id] = state
            }
            if case .hit = state { continue }       // a hit tile stays on the line and fades
            node.position = CGPoint(x: laneX(tile.lane), y: y)
            if tile.id == engine.nextIndex && !engine.isOver {
                outline.isHidden = false
                outline.position = node.position
            }
        }
    }

    private func laneX(_ lane: Side) -> CGFloat { size.width * (lane == .left ? 0.25 : 0.75) }

    private func makeNode(for tile: Tile) -> SKSpriteNode {
        let node = SKSpriteNode(texture: tileTexture, size: tileSize)
        node.zPosition = 2
        addChild(node)
        tileNodes[tile.id] = node
        drawn[tile.id] = .waiting
        return node
    }

    private func show(_ state: GameEngine.TileState, on node: SKSpriteNode) {
        node.removeAllActions()
        switch state {
        case .waiting:
            node.alpha = 1
            node.colorBlendFactor = 0
        case .hit:
            node.color = Palette.ui(.brass)
            node.colorBlendFactor = 1
            node.texture = plainTexture
            var effect = [SKAction.fadeOut(withDuration: 0.25)]
            if !UIAccessibility.isReduceMotionEnabled { effect.append(.scale(to: 1.15, duration: 0.25)) }
            node.run(.group(effect))
        case .lost:
            node.color = Palette.ui(.feltRed)
            node.colorBlendFactor = 1
            node.texture = plainTexture
            node.run(.fadeAlpha(to: 0.35, duration: 0.2))
        }
    }

    private static func glossyTile(size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in
            let rect = CGRect(origin: .zero, size: size)
            UIBezierPath(roundedRect: rect, cornerRadius: corner).addClip()
            Palette.ui(.ink).setFill()
            UIBezierPath(rect: rect).fill()
            let shine = UIBezierPath(
                roundedRect: CGRect(x: 10, y: 8, width: size.width - 20, height: size.height * 0.3), cornerRadius: 12)
            UIColor.white.withAlphaComponent(0.16).setFill()
            shine.fill()
            UIColor.black.withAlphaComponent(0.45).setFill()
            UIBezierPath(rect: CGRect(x: 0, y: size.height - 8, width: size.width, height: 8)).fill()
        }
    }

    /// White, so that it can be tinted for hit and lost tiles.
    private static func plainTile(size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: corner).fill()
        }
    }
}
