import AppKit
import CoreGraphics

enum Noise {
    static func hash(_ x: Int, _ y: Int, _ seed: Int = 0) -> Float {
        var n = x &* 374761393 &+ y &* 668265263 &+ seed &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        n = n ^ (n >> 16)
        return Float(n & 0xFFFFFF) / Float(0xFFFFFF)
    }

    /// Value noise. `period` > 0 makes the lattice wrap, so textures tile seamlessly.
    static func value(_ x: Float, _ y: Float, period: Int = 0, seed: Int = 0) -> Float {
        let xi = Int(floor(x)), yi = Int(floor(y))
        let tx = x - Float(xi), ty = y - Float(yi)
        let fx = tx * tx * (3 - 2 * tx)
        let fy = ty * ty * (3 - 2 * ty)
        func h(_ a: Int, _ b: Int) -> Float {
            if period > 0 {
                return hash(((a % period) + period) % period, ((b % period) + period) % period, seed)
            }
            return hash(a, b, seed)
        }
        let a = h(xi, yi), b = h(xi + 1, yi), c = h(xi, yi + 1), d = h(xi + 1, yi + 1)
        let top = a + (b - a) * fx
        let bot = c + (d - c) * fx
        return top + (bot - top) * fy
    }

    static func fbm(_ x: Float, _ y: Float, octaves: Int = 4, period: Int = 0, seed: Int = 0) -> Float {
        var sum: Float = 0, amp: Float = 0.5, f: Float = 1, norm: Float = 0
        var per = period
        for o in 0..<octaves {
            sum += amp * value(x * f, y * f, period: per, seed: seed + o)
            norm += amp
            amp *= 0.5
            f *= 2
            if per > 0 { per *= 2 }
        }
        return sum / norm
    }
}

enum TexKit {
    typealias RGBA = (Float, Float, Float, Float)

    private static func byte(_ v: Float) -> UInt8 { UInt8(max(0, min(255, v * 255))) }

    static func make(_ w: Int, _ h: Int, _ f: (Int, Int) -> RGBA) -> CGImage {
        var data = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let c = f(x, y)
                let i = (y * w + x) * 4
                data[i] = byte(c.0); data[i + 1] = byte(c.1); data[i + 2] = byte(c.2); data[i + 3] = byte(c.3)
            }
        }
        let provider = CGDataProvider(data: Data(data) as CFData)!
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    static func image(_ cg: CGImage) -> NSImage {
        NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    static func normalMap(_ n: Int, strength: Float, height: (Float, Float) -> Float) -> CGImage {
        var hs = [Float](repeating: 0, count: n * n)
        for y in 0..<n {
            for x in 0..<n { hs[y * n + x] = height(Float(x) / Float(n), Float(y) / Float(n)) }
        }
        func H(_ x: Int, _ y: Int) -> Float { hs[((y + n) % n) * n + ((x + n) % n)] }
        return make(n, n) { x, y in
            let dx = (H(x + 1, y) - H(x - 1, y)) * strength
            let dy = (H(x, y + 1) - H(x, y - 1)) * strength
            let l = (dx * dx + dy * dy + 1).squareRoot()
            let nx: Float = (-dx / l) * 0.5 + 0.5
            let ny: Float = (-dy / l) * 0.5 + 0.5
            let nz: Float = (1 / l) * 0.5 + 0.5
            return (nx, ny, nz, 1)
        }
    }

    static func featherNormal(_ n: Int = 256) -> CGImage {
        normalMap(n, strength: 5) { u, v in
            let fine = Noise.fbm(u * 48, v * 48, octaves: 3, period: 48)
            let streak = sin(v * 2 * Float.pi * 24 + 5 * Noise.fbm(u * 8, v * 8, octaves: 2, period: 8))
            return fine * 0.6 + streak * 0.08
        }
    }

    static func waterNormal(_ n: Int = 256) -> CGImage {
        normalMap(n, strength: 3.5) { u, v in
            Noise.fbm(u * 8, v * 8, octaves: 4, period: 8) + 0.3 * Noise.fbm(u * 24, v * 24, octaves: 2, period: 24, seed: 4)
        }
    }

    static func sandNormal(_ n: Int = 256) -> CGImage {
        normalMap(n, strength: 2.2) { u, v in
            Noise.fbm(u * 32, v * 32, octaves: 3, period: 32) + 0.4 * Noise.fbm(u * 6, v * 6, octaves: 2, period: 6, seed: 3)
        }
    }

    static func grayNoise(_ n: Int, base: Float, amp: Float, freq: Int) -> CGImage {
        make(n, n) { x, y in
            let fx: Float = Float(x) / Float(n) * Float(freq)
            let fy: Float = Float(y) / Float(n) * Float(freq)
            let nv: Float = Noise.fbm(fx, fy, octaves: 3, period: freq)
            let v: Float = base + (nv - 0.5) * amp
            return (v, v, v, 1)
        }
    }

    static func asphalt(_ n: Int = 512, lines: Bool = true, base: Float = 0.13) -> CGImage {
        make(n, n) { x, y in
            let u = Float(x) / Float(n), v = Float(y) / Float(n)
            var c = base + (Noise.fbm(u * 40, v * 40, octaves: 3, period: 40) - 0.5) * 0.10
            c += (Noise.hash(x, y, 7) - 0.5) * 0.04
            if lines && (u < 0.025 || u > 0.975) { c = 0.72 }
            return (c, c, c * 1.02, 1)
        }
    }

    static func slabs(_ n: Int, cols: Int, rows: Int, base: (Float, Float, Float), mortar: (Float, Float, Float)) -> CGImage {
        make(n, n) { x, y in
            let cw = Float(n) / Float(cols), ch = Float(n) / Float(rows)
            let cx = Int(Float(x) / cw), cy = Int(Float(y) / ch)
            let fx = Float(x).truncatingRemainder(dividingBy: cw) / cw
            let fy = Float(y).truncatingRemainder(dividingBy: ch) / ch
            if fx < 0.04 || fy < 0.06 { return (mortar.0, mortar.1, mortar.2, 1) }
            let var1 = 0.82 + 0.3 * Noise.hash(cx, cy, 5)
            let grain = 0.92 + 0.16 * Noise.fbm(Float(x) / 8, Float(y) / 8, octaves: 2)
            let k = var1 * grain
            return (base.0 * k, base.1 * k, base.2 * k, 1)
        }
    }

    static func bricks(_ n: Int, base: (Float, Float, Float), mortar: (Float, Float, Float)) -> CGImage {
        let rows = 16, cols = 8
        return make(n, n) { x, y in
            let ch = n / rows, cw = n / cols
            let row = y / ch
            let xo = (row % 2 == 0) ? x : (x + cw / 2) % n
            let col = xo / cw
            let fx = Float(xo % cw) / Float(cw)
            let fy = Float(y % ch) / Float(ch)
            if fx < 0.06 || fy < 0.12 { return (mortar.0, mortar.1, mortar.2, 1) }
            let k = 0.75 + 0.5 * Noise.hash(col, row, 11)
            return (base.0 * k, base.1 * k, base.2 * k, 1)
        }
    }

    static func roofTiles(_ n: Int = 256) -> CGImage {
        make(n, n) { x, y in
            let rows = 16, cols = 16
            let ch = n / rows, cw = n / cols
            let row = y / ch
            let xo = (row % 2 == 0) ? x : (x + cw / 2) % n
            let fx = Float(xo % cw) / Float(cw)
            let fy = Float(y % ch) / Float(ch)
            let shade = 0.55 + 0.45 * sin(fx * Float.pi)
            let edge: Float = fy > 0.85 ? 0.55 : 1.0
            let k = shade * edge * (0.85 + 0.3 * Noise.hash(xo / cw, row, 2))
            return (0.20 * k, 0.22 * k, 0.25 * k, 1)
        }
    }

    static func planks(_ n: Int = 256) -> CGImage {
        make(n, n) { x, y in
            let boards = 8
            let bw = n / boards
            let b = x / bw
            let fx = Float(x % bw) / Float(bw)
            if fx < 0.04 { return (0.08, 0.05, 0.03, 1) }
            let grain = 0.8 + 0.4 * Noise.fbm(Float(x) / 40, Float(y) / 4, octaves: 3)
            let k = grain * (0.85 + 0.3 * Noise.hash(b, 0, 3))
            return (0.52 * k, 0.36 * k, 0.22 * k, 1)
        }
    }

    /// Returns (diffuse, emission) pair for a lit-window facade.
    static func windows(w: Int, h: Int, cols: Int, rows: Int, litProb: Float, palette: [V3], wall: V3, seed: Int) -> (CGImage, CGImage) {
        func cell(_ x: Int, _ y: Int) -> (Bool, Bool, V3) {
            let cw = max(w / cols, 1), ch = max(h / rows, 1)
            let cx = x / cw, cy = y / ch
            let fx = Float(x % cw) / Float(cw)
            let fy = Float(y % ch) / Float(ch)
            let inWin = fx > 0.2 && fx < 0.8 && fy > 0.18 && fy < 0.78
            let lit = Noise.hash(cx, cy, seed) < litProb
            let pi = Int(Noise.hash(cx, cy, seed + 9) * Float(palette.count)) % max(palette.count, 1)
            let pc = palette.isEmpty ? V3(1, 0.8, 0.5) : palette[pi]
            return (inWin, lit, pc * (0.7 + 0.3 * Noise.hash(cx, cy, seed + 3)))
        }
        let diff = make(w, h) { x, y in
            let c = cell(x, y)
            if c.0 {
                if c.1 { return (c.2.x * 0.4, c.2.y * 0.4, c.2.z * 0.4, 1) }
                return (0.03, 0.04, 0.06, 1)
            }
            let k = 0.85 + 0.3 * Noise.fbm(Float(x) / 16, Float(y) / 16, octaves: 2)
            return (wall.x * k, wall.y * k, wall.z * k, 1)
        }
        let emis = make(w, h) { x, y in
            let c = cell(x, y)
            if c.0 && c.1 { return (c.2.x, c.2.y, c.2.z, 1) }
            return (0, 0, 0, 1)
        }
        return (diff, emis)
    }

    static func text(_ s: String, w: Int, h: Int, fontSize: CGFloat, fg: NSColor, bg: NSColor) -> CGImage {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
            return make(w, h) { _, _ in (0.5, 0.5, 0.5, 1) }
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        bg.setFill()
        NSRect(x: 0, y: 0, width: w, height: h).fill()
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: fg, .paragraphStyle: style]
        let size = (s as NSString).size(withAttributes: attrs)
        (s as NSString).draw(in: NSRect(x: 0, y: (CGFloat(h) - size.height) / 2, width: CGFloat(w), height: size.height),
                             withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
        if let cg = rep.cgImage { return cg }
        return make(w, h) { _, _ in (0.5, 0.5, 0.5, 1) }
    }

    static func glow(_ n: Int = 128) -> CGImage {
        make(n, n) { x, y in
            let dx = (Float(x) + 0.5) / Float(n) * 2 - 1
            let dy = (Float(y) + 0.5) / Float(n) * 2 - 1
            let d = (dx * dx + dy * dy).squareRoot()
            let a = pow(max(0, 1 - d), 2.2)
            return (a, a, a, a)
        }
    }

    static func dot(_ n: Int = 64) -> CGImage {
        make(n, n) { x, y in
            let dx = (Float(x) + 0.5) / Float(n) * 2 - 1
            let dy = (Float(y) + 0.5) / Float(n) * 2 - 1
            let d = (dx * dx + dy * dy).squareRoot()
            let a = smoothf(1, 0.2, d)
            return (a, a, a, a)
        }
    }

    static func ellipse(_ w: Int, _ h: Int) -> CGImage {
        make(w, h) { x, y in
            let dx = (Float(x) + 0.5) / Float(w) * 2 - 1
            let dy = (Float(y) + 0.5) / Float(h) * 2 - 1
            let d = (dx * dx + dy * dy).squareRoot()
            let a = smoothf(1, 0.65, d)
            return (a, a, a, a)
        }
    }

    static func streak(_ w: Int, _ h: Int) -> CGImage {
        make(w, h) { x, y in
            let dx = (Float(x) + 0.5) / Float(w) * 2 - 1
            let v = (Float(y) + 0.5) / Float(h)
            let a = exp(-dx * dx * 6) * sin(v * Float.pi)
            return (a, a, a, a)
        }
    }

    static func foam(_ n: Int = 256) -> CGImage {
        make(n, n) { x, y in
            let u = Float(x) / Float(n), v = Float(y) / Float(n)
            let f = Noise.fbm(u * 10, v * 10, octaves: 4, period: 10)
            let a = smoothf(0.5, 0.72, f)
            return (a, a, a, a)
        }
    }
}
