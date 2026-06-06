import Foundation

// MARK: - Constants

enum C {
    static let width:        Float = 800
    static let height:       Float = 600

    static let paddleW:      Float = 96
    static let paddleH:      Float = 14
    static let paddleY:      Float = height - 48       // centre-Y of paddle
    static let paddleSpeed:  Float = 8.0

    static let ballSz:       Float = 12
    static let ballSpeed0:   Float = 5.0
    static let ballSpeedMax: Float = 10.0

    // Brick grid
    static let cols:         Int   = 10
    static let rows:         Int   = 6
    static let brickW:       Float = 68
    static let brickH:       Float = 22
    static let brickPadX:    Float = 8          // horizontal gap between bricks
    static let brickPadY:    Float = 6          // vertical gap between bricks
    static let brickOffsetX: Float = 16         // left margin
    static let brickOffsetY: Float = 60         // top margin

    static let lives:        Int   = 3
}

// MARK: - Phase

enum Phase { case waiting, playing, dead, over }

// MARK: - Brick

struct Brick {
    var alive: Bool
    var row:   Int
    var col:   Int

    var x: Float { C.brickOffsetX + Float(col) * (C.brickW + C.brickPadX) }
    var y: Float { C.brickOffsetY + Float(row) * (C.brickH + C.brickPadY) }
}

// MARK: - GameState

final class GameState {

    var paddleX: Float = C.width / 2     // centre-X of paddle
    var ballX:   Float = C.width / 2
    var ballY:   Float = C.paddleY - C.paddleH / 2 - C.ballSz / 2 - 1
    var ballVX:  Float = 0
    var ballVY:  Float = 0

    var score:   Int   = 0
    var lives:   Int   = C.lives
    var level:   Int   = 1

    var bricks: [Brick] = []
    var phase:  Phase   = .waiting

    var leftPressed  = false
    var rightPressed = false

    var soundWall   = false
    var soundBrick  = false
    var soundPaddle = false
    var soundDead   = false

    init() { resetBricks() }

    // MARK: Window title

    var windowTitle: String {
        switch phase {
        case .waiting: return "BREAKOUT  ·  Level \(level)  ·  SPACE to launch"
        case .over where lives <= 0:
            return "BREAKOUT  ·  GAME OVER  ·  Score: \(score)  ·  SPACE to restart"
        case .over:
            return "BREAKOUT  ·  YOU WIN!  ·  Score: \(score)  ·  SPACE for next level"
        default:
            return "BREAKOUT  ·  Score: \(score)  ·  Lives: \(lives)"
        }
    }

    // MARK: Public

    func pressSpace() {
        switch phase {
        case .waiting:
            launch()
        case .dead:
            // re-attach ball, wait for next launch
            resetBall()
            phase = .waiting
        case .over where lives <= 0:
            fullReset()
        case .over:
            level += 1
            resetBricks()
            resetBall()
            phase = .waiting
        default:
            break
        }
    }

    func update() {
        guard phase == .playing else { return }
        movePaddle()
        moveBall()
    }

    // MARK: Private

    private func launch() {
        let angle = Float.random(in: -35...35) * (.pi / 180)
        let speed = C.ballSpeed0 + Float(level - 1) * 0.4
        ballVX =  speed * sin(angle)
        ballVY = -speed * cos(angle)   // upward
        phase  = .playing
    }

    private func resetBall() {
        paddleX = C.width / 2
        ballX   = C.width / 2
        ballY   = C.paddleY - C.paddleH / 2 - C.ballSz / 2 - 1
        ballVX  = 0
        ballVY  = 0
    }

    private func resetBricks() {
        bricks = []
        for row in 0..<C.rows {
            for col in 0..<C.cols {
                bricks.append(Brick(alive: true, row: row, col: col))
            }
        }
    }

    private func fullReset() {
        score = 0; lives = C.lives; level = 1
        resetBricks()
        resetBall()
        phase = .waiting
    }

    private func movePaddle() {
        let half = C.paddleW / 2
        if leftPressed  { paddleX -= C.paddleSpeed }
        if rightPressed { paddleX += C.paddleSpeed }
        paddleX = paddleX.clamped(to: half...(C.width - half))

        // Keep ball attached if still waiting (shouldn't happen mid-play, but guard anyway)
    }

    private func moveBall() {
        ballX += ballVX
        ballY += ballVY

        let hb = C.ballSz / 2

        // Left / right walls
        if ballX - hb <= 0 {
            ballX = hb; ballVX = abs(ballVX); soundWall = true
        } else if ballX + hb >= C.width {
            ballX = C.width - hb; ballVX = -abs(ballVX); soundWall = true
        }

        // Top wall
        if ballY - hb <= 0 {
            ballY = hb; ballVY = abs(ballVY); soundWall = true
        }

        // Bottom — lose a life
        if ballY + hb >= C.height {
            lives -= 1
            soundDead = true
            if lives <= 0 {
                phase = .over
            } else {
                phase = .dead
            }
            return
        }

        // Paddle collision
        let pLeft  = paddleX - C.paddleW / 2
        let pRight = paddleX + C.paddleW / 2
        let pTop   = C.paddleY - C.paddleH / 2

        if ballVY > 0,
           ballY + hb >= pTop,
           ballY - hb <= C.paddleY + C.paddleH / 2,
           ballX + hb >= pLeft,
           ballX - hb <= pRight {
            ballY = pTop - hb
            // Angle based on hit position along paddle (-1…1)
            let hitNorm = ((ballX - paddleX) / (C.paddleW / 2)).clamped(to: -0.85...0.85)
            let angle   = hitNorm * (65 * Float.pi / 180)
            let speed   = min(hypot(ballVX, ballVY) + 0.15, C.ballSpeedMax)
            ballVX = speed * sin(angle)
            ballVY = -speed * cos(angle)
            soundPaddle = true
        }

        // Brick collisions
        brickCollision(hb: hb)

        // All bricks cleared?
        if bricks.allSatisfy({ !$0.alive }) {
            ballVX = 0; ballVY = 0
            phase = .over
        }
    }

    private func brickCollision(hb: Float) {
        for i in 0..<bricks.count {
            guard bricks[i].alive else { continue }
            let b    = bricks[i]
            let bx   = b.x
            let by   = b.y
            let bx2  = bx + C.brickW
            let by2  = by + C.brickH

            guard ballX + hb > bx,  ballX - hb < bx2,
                  ballY + hb > by,  ballY - hb < by2 else { continue }

            bricks[i].alive = false
            score += (C.rows - b.row) * 10   // top rows worth more

            // Determine which side was hit to reflect correctly
            let overlapL = (ballX + hb) - bx
            let overlapR = bx2 - (ballX - hb)
            let overlapT = (ballY + hb) - by
            let overlapB = by2 - (ballY - hb)
            let minH = min(overlapL, overlapR)
            let minV = min(overlapT, overlapB)

            if minH < minV {
                ballVX = overlapL < overlapR ? -abs(ballVX) : abs(ballVX)
            } else {
                ballVY = overlapT < overlapB ? -abs(ballVY) : abs(ballVY)
            }

            soundBrick = true
            break
        }
    }
}

// MARK: - Utility

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        max(range.lowerBound, min(self, range.upperBound))
    }
}
