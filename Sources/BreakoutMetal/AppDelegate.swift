import AppKit
import Metal

final class AppDelegate: NSObject, NSApplicationDelegate {

    var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let device = MTLCreateSystemDefaultDevice() else {
            fatalError("No Metal device found")
        }

        let frame = NSRect(x: 0, y: 0, width: Int(C.width), height: Int(C.height))
        let view  = GameView(frame: frame, device: device)

        window = NSWindow(
            contentRect:  frame,
            styleMask:    [.titled, .closable, .miniaturizable],
            backing:      .buffered,
            defer:        false
        )
        window.title          = "BREAKOUT  ·  ←/→ or A/D to move  ·  SPACE to launch"
        window.contentView    = view
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        view.window?.makeFirstResponder(view)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
