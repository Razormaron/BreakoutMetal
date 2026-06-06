import Metal
import MetalKit

struct Vertex {
    var position: SIMD2<Float>
    var color:    SIMD4<Float>
}

final class Renderer: NSObject, MTKViewDelegate {

    let commandQueue: MTLCommandQueue
    let pipeline:     MTLRenderPipelineState
    let vertexBuffer: MTLBuffer

    weak var gameState: GameState?
    var onTitleChange: ((String) -> Void)?
    private var lastTitle = ""
    private let audio = AudioManager()

    private static let rowColors: [SIMD4<Float>] = [
        SIMD4(1.00, 0.25, 0.25, 1),
        SIMD4(1.00, 0.55, 0.10, 1),
        SIMD4(1.00, 0.90, 0.15, 1),
        SIMD4(0.25, 0.90, 0.35, 1),
        SIMD4(0.25, 0.75, 1.00, 1),
        SIMD4(0.80, 0.30, 1.00, 1),
    ]

    private static let segPatterns: [[Bool]] = [
        [true,  true,  true,  true,  true,  true,  false],
        [false, true,  true,  false, false, false, false],
        [true,  true,  false, true,  true,  false, true ],
        [true,  true,  true,  true,  false, false, true ],
        [false, true,  true,  false, false, true,  true ],
        [true,  false, true,  true,  false, true,  true ],
        [true,  false, true,  true,  true,  true,  true ],
        [true,  true,  true,  false, false, false, false],
        [true,  true,  true,  true,  true,  true,  true ],
        [true,  true,  true,  true,  false, true,  true ],
    ]

    private let digitW:   Float = 24
    private let digitH:   Float = 38
    private let digitGap: Float = 5

    init(device: MTLDevice, pixelFormat: MTLPixelFormat) throws {
        commandQueue = device.makeCommandQueue()!

        let library = try device.makeLibrary(source: metalShaderSource, options: nil)

        let vd = MTLVertexDescriptor()
        vd.attributes[0].format      = .float2
        vd.attributes[0].offset      = 0
        vd.attributes[0].bufferIndex = 0
        vd.attributes[1].format      = .float4
        vd.attributes[1].offset      = MemoryLayout<Vertex>.offset(of: \.color)!
        vd.attributes[1].bufferIndex = 0
        vd.layouts[0].stride         = MemoryLayout<Vertex>.stride

        let pd = MTLRenderPipelineDescriptor()
        pd.vertexFunction                  = library.makeFunction(name: "vertex_main")!
        pd.fragmentFunction                = library.makeFunction(name: "fragment_main")!
        pd.colorAttachments[0].pixelFormat = pixelFormat
        pd.vertexDescriptor                = vd

        pipeline     = try device.makeRenderPipelineState(descriptor: pd)
        vertexBuffer = device.makeBuffer(length: 2048 * MemoryLayout<Vertex>.stride,
                                         options: .storageModeShared)!
        super.init()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let gs = gameState else { return }

        gs.update()

        if gs.soundWall   { audio.playWall();   gs.soundWall   = false }
        if gs.soundBrick  { audio.playBrick();  gs.soundBrick  = false }
        if gs.soundPaddle { audio.playPaddle(); gs.soundPaddle = false }
        if gs.soundDead   { audio.playDead();   gs.soundDead   = false }

        let title = gs.windowTitle
        if title != lastTitle {
            lastTitle = title
            DispatchQueue.main.async { [weak self] in self?.onTitleChange?(title) }
        }

        var verts = UnsafeMutableBufferPointer<Vertex>(
            start: vertexBuffer.contents().assumingMemoryBound(to: Vertex.self),
            count: 2048)
        var vertCount = 0
        buildGeometry(gs, into: &verts, count: &vertCount)

        guard vertCount > 0,
              let rpd    = view.currentRenderPassDescriptor,
              let cmdBuf = commandQueue.makeCommandBuffer(),
              let enc    = cmdBuf.makeRenderCommandEncoder(descriptor: rpd)
        else { return }

        enc.setRenderPipelineState(pipeline)
        enc.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertCount)
        enc.endEncoding()

        if let drawable = view.currentDrawable { cmdBuf.present(drawable) }
        cmdBuf.commit()
    }

    private func buildGeometry(_ gs: GameState,
                               into v: inout UnsafeMutableBufferPointer<Vertex>,
                               count: inout Int) {
        let white  = SIMD4<Float>(1, 1, 1, 1)
        let dimmed = SIMD4<Float>(0.3, 0.3, 0.3, 1)

        for brick in gs.bricks where brick.alive {
            let col = Renderer.rowColors[brick.row % Renderer.rowColors.count]
            addRect(&v, &count, x: brick.x, y: brick.y, w: C.brickW - 2, h: C.brickH - 2, c: col)
        }

        addRect(&v, &count,
                x: gs.paddleX - C.paddleW / 2, y: C.paddleY - C.paddleH / 2,
                w: C.paddleW, h: C.paddleH, c: white)

        let hb = C.ballSz / 2
        addRect(&v, &count, x: gs.ballX - hb, y: gs.ballY - hb, w: C.ballSz, h: C.ballSz, c: white)

        for i in 0..<gs.lives {
            addRect(&v, &count, x: 12 + Float(i) * 18, y: C.height - 18, w: 12, h: 8, c: white)
        }

        addNumber(&v, &count, value: gs.score, centreX: C.width / 2,  topY: 10, c: white)
        addNumber(&v, &count, value: gs.level, centreX: C.width - 30, topY: 10, c: dimmed)
    }

    private func addNumber(_ v: inout UnsafeMutableBufferPointer<Vertex>, _ n: inout Int,
                           value: Int, centreX: Float, topY: Float, c: SIMD4<Float>) {
        let ds     = decompose(value)
        let totalW = Float(ds.count) * digitW + Float(ds.count - 1) * digitGap
        var x      = centreX - totalW / 2
        for d in ds { addDigit(&v, &n, d: d, x: x, y: topY, c: c); x += digitW + digitGap }
    }

    private func decompose(_ n: Int) -> [Int] {
        if n == 0 { return [0] }
        var digits: [Int] = []
        var v = n
        while v > 0 { digits.insert(v % 10, at: 0); v /= 10 }
        return digits
    }

    private func addDigit(_ v: inout UnsafeMutableBufferPointer<Vertex>, _ n: inout Int,
                          d: Int, x: Float, y: Float, c: SIMD4<Float>) {
        guard d >= 0, d < Renderer.segPatterns.count else { return }
        let seg = Renderer.segPatterns[d]
        let w = digitW, h = digitH, sw: Float = 4
        let mid = (h / 2).rounded()

        if seg[0] { addRect(&v, &n, x: x,          y: y,              w: w,  h: sw,      c: c) }
        if seg[1] { addRect(&v, &n, x: x + w - sw, y: y,              w: sw, h: mid,     c: c) }
        if seg[2] { addRect(&v, &n, x: x + w - sw, y: y + mid,        w: sw, h: h - mid, c: c) }
        if seg[3] { addRect(&v, &n, x: x,          y: y + h - sw,     w: w,  h: sw,      c: c) }
        if seg[4] { addRect(&v, &n, x: x,          y: y + mid,        w: sw, h: h - mid, c: c) }
        if seg[5] { addRect(&v, &n, x: x,          y: y,              w: sw, h: mid,     c: c) }
        if seg[6] { addRect(&v, &n, x: x,          y: y + mid - sw/2, w: w,  h: sw,      c: c) }
    }

    private func addRect(_ v: inout UnsafeMutableBufferPointer<Vertex>, _ n: inout Int,
                         x: Float, y: Float, w: Float, h: Float, c: SIMD4<Float>) {
        let (x0, y0) = ndc(x.rounded(),     y.rounded()    )
        let (x1, y1) = ndc((x+w).rounded(), (y+h).rounded())
        v[n] = Vertex(position: [x0, y0], color: c); n += 1
        v[n] = Vertex(position: [x1, y0], color: c); n += 1
        v[n] = Vertex(position: [x0, y1], color: c); n += 1
        v[n] = Vertex(position: [x1, y0], color: c); n += 1
        v[n] = Vertex(position: [x1, y1], color: c); n += 1
        v[n] = Vertex(position: [x0, y1], color: c); n += 1
    }

    @inline(__always)
    private func ndc(_ gx: Float, _ gy: Float) -> (Float, Float) {
        ((gx / C.width) * 2 - 1, 1 - (gy / C.height) * 2)
    }
}
