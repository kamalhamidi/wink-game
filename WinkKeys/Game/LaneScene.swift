import SpriteKit

/// What the play screen needs from a game or from the tutorial.
@MainActor
protocol LaneDriver: AnyObject {
    var board: any LaneBoard { get }
    var closedLeft: Double { get }
    var closedRight: Double { get }
    var nextLane: Side? { get }
    func tick(now: TimeInterval)
}

/// Draws the two lanes as two big piano keys. The left lane is always on the left, in every language.
final class LaneScene: SKScene {
    private static let gap: CGFloat = 4
    private static let keyTravel: CGFloat = 8
    private static let hiddenTop: CGFloat = 20      // keeps the key's top edge off screen when it moves

    weak var driver: (any LaneDriver)?
    /// Called once, when the keys are really on screen.
    var onFirstFrame: (() -> Void)?
    private var framesDrawn = 0

    private let keyboard = SKNode()
    private var keys: [Side: SKNode] = [:]
    private var slotGlows: [Side: SKSpriteNode] = [:]
    private var tileNodes: [Int: SKSpriteNode] = [:]
    private var drawn: [Int: GameEngine.TileState] = [:]
    private let outline = SKSpriteNode()
    private var tileTexture: SKTexture?
    private var hitTexture: SKTexture?
    private var lostTexture: SKTexture?
    private let sparkTexture = SKTexture(image: LaneArt.spark())
    private var tileSize = CGSize.zero
    private var spriteSize = CGSize.zero            // the tile plus room for its shadow

    override init() {
        super.init(size: CGSize(width: 1, height: 1))
        scaleMode = .resizeFill
        backgroundColor = Palette.ui(.deepRed)
        outline.zPosition = 5
        addChild(keyboard)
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
        draw(driver.board, at: now)
    }

    override func didFinishUpdate() {
        guard let onFirstFrame, size.width > 1 else { return }
        framesDrawn += 1
        guard framesDrawn == 3 else { return }
        self.onFirstFrame = nil
        onFirstFrame()
    }

    private var hitLineY: CGFloat { size.height * (1 - Chart.hitLine) }
    private func laneX(_ lane: Side) -> CGFloat { size.width * (lane == .left ? 0.25 : 0.75) }

    private func layOut() {
        keyboard.removeAllChildren()
        tileNodes.values.forEach { $0.removeFromParent() }
        tileNodes = [:]
        drawn = [:]

        tileSize = CGSize(width: size.width / 2 - 40, height: min(112, size.height * 0.18))
        spriteSize = CGSize(
            width: tileSize.width + LaneArt.tileMargin * 2, height: tileSize.height + LaneArt.tileMargin * 2)
        tileTexture = SKTexture(image: LaneArt.tile(size: tileSize))
        hitTexture = SKTexture(image: LaneArt.flatTile(size: tileSize, color: Palette.ui(.brass)))
        lostTexture = SKTexture(image: LaneArt.flatTile(size: tileSize, color: Palette.ui(.feltRed)))
        outline.texture = SKTexture(image: LaneArt.outline(size: tileSize))
        outline.size = spriteSize

        let keySize = CGSize(
            width: (size.width - Self.gap) / 2, height: size.height + Self.hiddenTop - Self.keyTravel - 4)
        let keyTexture = SKTexture(image: LaneArt.whiteKey(size: keySize))
        let slotSize = CGSize(width: tileSize.width + 16, height: tileSize.height + 16)
        let slotTexture = SKTexture(image: LaneArt.slot(size: slotSize))
        for side in [Side.left, .right] {
            let key = SKNode()
            let ivory = SKSpriteNode(texture: keyTexture, size: keySize)
            ivory.position = CGPoint(
                x: side == .left ? keySize.width / 2 : size.width - keySize.width / 2,
                y: size.height + Self.hiddenTop - keySize.height / 2)
            key.addChild(ivory)
            // The hit line runs through the slot, from edge to edge of the key.
            let line = SKSpriteNode(color: Palette.ui(.feltRed), size: CGSize(width: keySize.width, height: 3))
            line.position = CGPoint(x: ivory.position.x, y: hitLineY)
            key.addChild(line)
            let slot = SKSpriteNode(texture: slotTexture, size: slotSize)
            slot.position = CGPoint(x: laneX(side), y: hitLineY)
            key.addChild(slot)
            let glow = SKSpriteNode(texture: hitTexture, size: spriteSize)
            glow.position = slot.position
            glow.alpha = 0
            key.addChild(glow)
            keyboard.addChild(key)
            keys[side] = key
            slotGlows[side] = glow
        }

        let shadowSize = CGSize(width: size.width, height: 44)
        let shadow = SKSpriteNode(texture: SKTexture(image: LaneArt.railShadow(size: shadowSize)), size: shadowSize)
        shadow.position = CGPoint(x: size.width / 2, y: size.height - shadowSize.height / 2)
        shadow.zPosition = 8
        keyboard.addChild(shadow)
    }

    private func draw(_ board: any LaneBoard, at now: TimeInterval) {
        let songTime = board.songTime(at: now)
        outline.isHidden = true
        slotGlows.values.forEach { $0.alpha = 0 }
        for tile in board.chart.tiles {
            let progress = 1 - (tile.time - songTime) / tile.visibleLead     // 0 at the top, 1 on the line
            let y = size.height + spriteSize.height / 2
                - CGFloat(progress) * (size.height + spriteSize.height / 2 - hitLineY)
            guard progress > -0.05, y > -spriteSize.height else {
                tileNodes.removeValue(forKey: tile.id)?.removeFromParent()
                continue
            }
            let state = board.states[tile.id]
            let node = tileNodes[tile.id] ?? makeNode(for: tile)
            if drawn[tile.id] != state {
                show(state, of: tile, on: node)
                drawn[tile.id] = state
            }
            if case .hit = state { continue }       // a hit tile stays in its slot and fades
            node.position = CGPoint(x: laneX(tile.lane), y: y)
            if tile.id == board.nextIndex && !board.isOver {
                outline.isHidden = false
                outline.position = node.position
                // The slot warms up as the right moment comes and cools down after it.
                let closeness = 1 - abs(songTime - tile.time) / tile.window
                slotGlows[tile.lane]?.alpha = CGFloat(max(0, closeness)) * 0.55
            }
        }
    }

    private func makeNode(for tile: Tile) -> SKSpriteNode {
        let node = SKSpriteNode(texture: tileTexture, size: spriteSize)
        node.zPosition = 3
        addChild(node)
        tileNodes[tile.id] = node
        drawn[tile.id] = .waiting
        return node
    }

    private func show(_ state: GameEngine.TileState, of tile: Tile, on node: SKSpriteNode) {
        let isCalm = UIAccessibility.isReduceMotionEnabled
        switch state {
        case .waiting:
            break
        case .hit(let judgement):
            node.texture = hitTexture
            node.position = CGPoint(x: laneX(tile.lane), y: hitLineY)
            node.run(.sequence([.wait(forDuration: 0.06), .fadeOut(withDuration: 0.24)]))
            guard !isCalm else { return }
            node.run(.sequence([.scale(to: 0.94, duration: 0.05), .scale(to: 1.0, duration: 0.12)]))
            press(tile.lane)
            burst(from: node.position, sparks: judgement == .perfect ? 12 : 5)
        case .lost(let reason):
            node.texture = lostTexture
            node.run(.fadeAlpha(to: 0.4, duration: 0.2))
            guard !isCalm else { return }
            node.run(.rotate(toAngle: tile.lane == .left ? 0.07 : -0.07, duration: 0.15))
            if reason == .wrongLane { shake(tile.lane) }
        }
    }

    /// The whole key goes down, like a real one.
    private func press(_ lane: Side) {
        guard let key = keys[lane] else { return }
        key.removeAllActions()
        key.position = .zero
        let down = SKAction.moveTo(y: -Self.keyTravel, duration: 0.04)
        let up = SKAction.moveTo(y: 0, duration: 0.18)
        up.timingMode = .easeOut
        key.run(.sequence([down, up]))
    }

    private func shake(_ lane: Side) {
        guard let key = keys[lane] else { return }
        key.removeAllActions()
        key.position = .zero
        key.run(.sequence([-5, 5, -3, 0].map { .moveTo(x: $0, duration: 0.045) }))
    }

    private func burst(from point: CGPoint, sparks: Int) {
        for index in 0..<sparks {
            let spark = SKSpriteNode(texture: sparkTexture)
            let angle = CGFloat(index) / CGFloat(sparks) * 2 * .pi + .random(in: -0.2...0.2)
            let edge = CGPoint(
                x: point.x + cos(angle) * tileSize.width * 0.5, y: point.y + sin(angle) * tileSize.height * 0.5)
            spark.position = edge
            spark.setScale(.random(in: 0.5...1))
            spark.zPosition = 6
            addChild(spark)
            let reach = CGFloat.random(in: 26...58)
            let fly = SKAction.moveBy(x: cos(angle) * reach, y: sin(angle) * reach + 12, duration: 0.42)
            fly.timingMode = .easeOut
            spark.run(.sequence([
                .group([fly, .scale(to: 0.1, duration: 0.42), .fadeAlpha(to: 0.2, duration: 0.42)]), .removeFromParent(),
            ]))
        }
    }
}
