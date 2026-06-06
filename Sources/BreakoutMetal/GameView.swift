import AppKit
import MetalKit

final class GameView: MTKView {

    let gameState = GameState()
    private(set) var renderer: Renderer!

    required init(coder: NSCoder) { fatalError() }

    init(frame: NSRect, device: MTLDevice) {
        super.init(frame: frame, device: device)

        colorPixelFormat         = .bgra8Unorm
        clearColor               = MTLClearColor(red: 0.05, green: 0.05, blue: 0.1, alpha: 1)
        preferredFramesPerSecond = 60
        isPaused                 = false
        enableSetNeedsDisplay    = false
        layer?.isOpaque          = true

        do {
            renderer = try Renderer(device: device, pixelFormat: colorPixelFormat)
        } catch {
            fatalError("Renderer init failed: \(error)")
        }
        renderer.gameState = gameState
        renderer.onTitleChange = { [weak self] title in
            self?.window?.title = title
        }
        self.delegate = renderer
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard !event.isARepeat else { return }
        switch event.keyCode {
        case 123, 0: gameState.leftPressed  = true   // ← / A
        case 124, 2: gameState.rightPressed = true   // → / D
        case 49:     gameState.pressSpace()           // Space
        default:     super.keyDown(with: event)
        }
    }

    override func keyUp(with event: NSEvent) {
        switch event.keyCode {
        case 123, 0: gameState.leftPressed  = false
        case 124, 2: gameState.rightPressed = false
        default:     super.keyUp(with: event)
        }
    }
}
