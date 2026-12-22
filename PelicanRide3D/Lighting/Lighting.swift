import SceneKit
import AppKit
import simd

struct SkySpec {
    var top: NSColor
    var horizon: NSColor
    var bottom: NSColor
    var stars: Float = 0
    var clouds: Float = 0
    var cloudColor: NSColor = .white
}

enum SkyGen {
    static func rgb3(_ c: NSColor) -> V3 {
        let s = c.usingColorSpace(.sRGB) ?? c
        return V3(Float(s.redComponent), Float(s.greenComponent), Float(s.blueComponent))
    }

    /// Equirectangular sky. Used for the visible background and (smaller) as the IBL source,
    /// so reflections on PBR surfaces always match the sky colours of the current world.
    static func make(_ s: SkySpec, w: Int, h: Int) -> CGImage {
        let top = rgb3(s.top), hor = rgb3(s.horizon), bot = rgb3(s.bottom), cc = rgb3(s.cloudColor)
        let stars = s.stars, clouds = s.clouds
        return TexKit.make(w, h) { x, y in
            let u = Float(x) / Float(w), v = Float(y) / Float(h)
            var c: V3
            if v < 0.5 {
                let t = pow(smoothf(0, 0.5, v), 0.8)
                c = lerp3(top, hor, t)
            } else {
                let t = smoothf(0.5, 0.75, v)
                c = lerp3(hor, bot, t)
            }
            if v < 0.5 {
                if clouds > 0 {
                    let n = Noise.fbm(u * 6, v * 12, octaves: 5, period: 6, seed: 21)
                    let a = smoothf(0.52 - 0.12 * clouds, 0.78, n) * clouds * smoothf(0.02, 0.18, v) * (1 - smoothf(0.4, 0.5, v) * 0.6)
                    c = lerp3(c, cc, min(a, 0.9))
                }
                if stars > 0 {
                    let hsh = Noise.hash(x, y, 77)
                    if hsh > 1 - 0.0025 * stars {
                        let b = (hsh - (1 - 0.0025 * stars)) / (0.0025 * stars)
                        c += V3(repeating: (0.4 + 0.6 * b) * (1 - v * 1.6))
                    }
                }
            }
            return (c.x, c.y, c.z, 1)
        }
    }
}
