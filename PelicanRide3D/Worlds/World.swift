import SceneKit
import AppKit
import simd

enum LightRole { case sun, ambient, accent }
enum FoliageKind { case leaf, palm, grass, snow }

final class LightEntry {
    let light: SCNLight
    let base: CGFloat
    let baseColor: NSColor
    let role: LightRole
    init(light: SCNLight, base: CGFloat, baseColor: NSColor, role: LightRole) {
        self.light = light; self.base = base; self.baseColor = baseColor; self.role = role
    }
}

struct FoliageEntry {
    let material: SCNMaterial
    let kind: FoliageKind
}

/// A world is an endless treadmill: the rider stays at the origin while identical chunks
/// of scenery scroll towards the camera and wrap seamlessly after `chunkLength`.
class World {
    let id: WorldID
    let root = SCNNode()
    let scroll = SCNNode()
    let fixed = SCNNode()          // non-scrolling lights, particles, far backdrop

    var chunkLength: Float = 48
    var speed: Float = 5.5
    var lights: [LightEntry] = []
    var foliage: [FoliageEntry] = []
    var animators: [(Float, Float) -> Void] = []
    var alwaysSnow = false

    var skySpec = SkySpec(top: .black, horizon: .gray, bottom: .black)
    var fogColor: NSColor = .gray
    var fogStart: CGFloat = 20
    var fogEnd: CGFloat = 110
    var fogExp: CGFloat = 1.5
    var iblIntensity: CGFloat = 1
    var fxName = "fx_day"
    var sunToward: V3? = nil
    var sunGlow: Float = 0

    private(set) var fade: CGFloat = 1
    private(set) var season: Season = .spring
    private var offset: Float = 0

    lazy var skyImage: CGImage = SkyGen.make(skySpec, w: 512, h: 256)
    lazy var iblImage: CGImage = SkyGen.make(skySpec, w: 128, h: 64)

    init(id: WorldID) {
        self.id = id
        root.addChildNode(scroll)
        root.addChildNode(fixed)
    }

    func build() {}

    // MARK: construction helpers

    func assemble(_ proto: SCNNode) {
        for k in -3...1 {
            let c = proto.clone()
            c.simdPosition = V3(0, 0, Float(k) * chunkLength)
            scroll.addChildNode(c)
        }
    }

    func forEachNamed(_ name: String, _ f: (SCNNode) -> Void) {
        scroll.enumerateChildNodes { node, _ in
            if node.name == name { f(node) }
        }
    }

    @discardableResult
    func addLight(_ type: SCNLight.LightType, color: NSColor, intensity: CGFloat, role: LightRole,
                  at p: V3 = V3(0, 0, 0), range: CGFloat = 0, shadow: Bool = false) -> SCNNode {
        let l = SCNLight()
        l.type = type
        l.color = color
        l.intensity = intensity
        if range > 0 {
            l.attenuationStartDistance = 0
            l.attenuationEndDistance = range
            l.attenuationFalloffExponent = 2
        }
        if shadow {
            l.castsShadow = true
            l.shadowMapSize = CGSize(width: 2048, height: 2048)
            l.shadowSampleCount = 8
            l.shadowRadius = 3
            l.shadowColor = NSColor(white: 0, alpha: 0.55)
            l.automaticallyAdjustsShadowProjection = true
            l.maximumShadowDistance = 45
            l.shadowCascadeCount = 3
        }
        let n = SCNNode()
        n.light = l
        n.simdPosition = p
        fixed.addChildNode(n)
        lights.append(LightEntry(light: l, base: intensity, baseColor: color, role: role))
        return n
    }

    @discardableResult
    func addSun(color: NSColor, intensity: CGFloat, toward: V3, shadow: Bool = true) -> SCNNode {
        let dir = simd_normalize(toward)
        let n = addLight(.directional, color: color, intensity: intensity, role: .sun, shadow: shadow)
        n.simdPosition = dir * 60
        n.simdLook(at: V3(0, 0, 0))
        return n
    }

    func leaf(_ m: SCNMaterial) { foliage.append(FoliageEntry(material: m, kind: .leaf)) }
    func palm(_ m: SCNMaterial) { foliage.append(FoliageEntry(material: m, kind: .palm)) }
    func grass(_ m: SCNMaterial) { foliage.append(FoliageEntry(material: m, kind: .grass)) }
    func snow(_ m: SCNMaterial) { foliage.append(FoliageEntry(material: m, kind: .snow)) }

    // MARK: runtime

    func update(dt: Float, speed: Float, time: Float) {
        offset += speed * dt
        if offset >= chunkLength { offset -= chunkLength }
        scroll.simdPosition = V3(0, 0, offset)
        for a in animators { a(dt, time) }
    }

    func setFade(_ f: CGFloat) {
        fade = f
        root.opacity = f
        root.isHidden = f < 0.003
        refreshLights()
    }

    func setSeason(_ s: Season) {
        season = s
        for f in foliage {
            switch f.kind {
            case .leaf:
                f.material.transparency = s == .winter ? 0 : 1
                f.material.diffuse.contents = s.leafColor
            case .palm:
                f.material.diffuse.contents = s == .winter ? s.leafColor.mixed(with: rgb(0.5, 0.55, 0.4), 0.5) : rgb(0.16, 0.50, 0.20).mixed(with: s.leafColor, 0.25)
            case .grass:
                f.material.diffuse.contents = s.grassColor
            case .snow:
                f.material.transparency = (s == .winter || alwaysSnow) ? 1 : 0
            }
        }
        refreshLights()
    }

    func refreshLights() {
        for e in lights {
            var mul: CGFloat = 1
            var color = e.baseColor
            switch e.role {
            case .sun:
                mul = season.sunMul
                color = e.baseColor.mixed(with: season.sunTint, 0.3)
            case .ambient:
                color = e.baseColor.mixed(with: season.ambientTint, 0.25)
            case .accent:
                break
            }
            e.light.intensity = e.base * fade * mul
            e.light.color = color
        }
    }
}

/// Reusable procedural props.
enum Props {
    static func willow(leaf: SCNMaterial, bark: SCNMaterial, seed: UInt64 = 3) -> SCNNode {
        let n = SCNNode()
        var rng = RNG(seed)
        let (tp, tr) = MeshBuilder.spline(
            [V3(0, 0, 0), V3(-0.1, 1.4, 0), V3(-0.5, 2.6, 0.05), V3(-0.9, 3.4, 0)], [0.24, 0.18, 0.14, 0.10], samples: 5)
        let trunk = MeshBuilder()
        trunk.addTube(tp, radii: tr, sides: 10)
        for i in 0..<6 {
            let a = Float(i) / 6 * 2 * Float.pi
            trunk.addTube([V3(-0.8, 3.2, 0), V3(-1.1 + cos(a) * 0.9, 3.6, sin(a) * 0.9)], radii: [0.07, 0.03], sides: 6)
        }
        n.addChildNode(trunk.node(bark))
        let crown = MeshBuilder()
        crown.addEllipsoid(center: V3(-1.0, 3.7, 0), radii: V3(1.4, 0.55, 1.4), segments: 14, rings: 8,
                           bump: { (d: V3) -> Float in
                               let a: Float = sin(d.x * 7)
                               let b: Float = cos(d.z * 6)
                               return 0.15 * a * b
                           })
        for _ in 0..<46 {
            let a = rng.range(0, 2 * Float.pi)
            let r = rng.range(0.4, 1.6)
            let x = -1.0 + cos(a) * r, z = sin(a) * r
            let len = rng.range(1.2, 2.5)
            let path = [V3(x, 3.5, z), V3(x + 0.05, 3.5 - len * 0.35, z), V3(x + 0.08, 3.5 - len * 0.7, z + 0.03), V3(x + 0.1, 3.5 - len, z)]
            crown.addTube(path, radii: [0.014, 0.012, 0.010, 0.006], sides: 3, caps: false)
        }
        n.addChildNode(crown.node(leaf))
        return n
    }

    static func broadleaf(leaf: SCNMaterial, bark: SCNMaterial, snow: SCNMaterial, scale: Float = 1, seed: UInt64 = 5) -> SCNNode {
        let n = SCNNode()
        var rng = RNG(seed)
        let trunk = MeshBuilder()
        trunk.addCylinder(from: V3(0, 0, 0), to: V3(0, 2.4, 0), r1: 0.22, r2: 0.12, sides: 9)
        n.addChildNode(trunk.node(bark))
        let crown = MeshBuilder()
        let cap = MeshBuilder()
        for i in 0..<5 {
            let c = V3(rng.range(-0.8, 0.8), 3.1 + rng.range(-0.2, 1.1), rng.range(-0.8, 0.8))
            let r = V3(repeating: rng.range(0.9, 1.4))
            let k = Float(i)
            let bump: (V3) -> Float = { (d: V3) -> Float in
                let a: Float = sin(d.x * 5 + k)
                let b: Float = cos(d.z * 4 + k)
                return 0.12 * a * b
            }
            crown.addEllipsoid(center: c, radii: r, segments: 12, rings: 8, bump: bump)
            cap.addEllipsoid(center: c + V3(0, 0.04, 0), radii: r * 1.02, segments: 12, rings: 8, lat: 0...0.3, bump: bump)
        }
        n.addChildNode(crown.node(leaf))
        n.addChildNode(cap.node(snow))
        n.simdScale = V3(repeating: scale)
        return n
    }

    static func palm(leaf: SCNMaterial, bark: SCNMaterial, seed: UInt64 = 7) -> SCNNode {
        let n = SCNNode()
        var rng = RNG(seed)
        let lean = rng.range(0.6, 1.2)
        let top = V3(lean, 5.5, 0)
        let (tp, tr) = MeshBuilder.spline([V3(0, 0, 0), V3(lean * 0.3, 2, 0), V3(lean * 0.8, 4, 0), top], [0.22, 0.17, 0.15, 0.13], samples: 5)
        let trunk = MeshBuilder()
        trunk.addTube(tp, radii: tr, sides: 9)
        n.addChildNode(trunk.node(bark))
        let fronds = MeshBuilder()
        for i in 0..<9 {
            let a = Float(i) / 9 * 2 * Float.pi + rng.range(-0.1, 0.1)
            let d = V3(cos(a), 0, sin(a))
            let path = [top, top + d * 1.0 + V3(0, 0.55, 0), top + d * 1.9 + V3(0, 0.5, 0), top + d * 2.6 + V3(0, -0.4, 0)]
            let (fp, fr) = MeshBuilder.spline(path, [0.06, 0.24, 0.20, 0.03], samples: 5)
            fronds.addTube(fp, radii: fr, sides: 6, flatten: 0.07, ref: V3(-d.z, 0, d.x), caps: false)
        }
        let fm = fronds.node(leaf)
        n.addChildNode(fm)
        return n
    }

    static func fir(green: SCNMaterial, snow: SCNMaterial, scale: Float = 1) -> SCNNode {
        let n = SCNNode()
        let g = MeshBuilder()
        let s = MeshBuilder()
        var y: Float = 0.6
        for i in 0..<4 {
            let r = 1.25 - Float(i) * 0.25
            let h: Float = 1.3
            g.addTube([V3(0, y, 0), V3(0, y + h, 0)], radii: [r, 0.03], sides: 10)
            s.addTube([V3(0, y + h * 0.38, 0), V3(0, y + h + 0.03, 0)], radii: [r * 0.6, 0.035], sides: 10)
            y += h * 0.65
        }
        g.addCylinder(from: V3(0, 0, 0), to: V3(0, 0.8, 0), r1: 0.12, sides: 6)
        n.addChildNode(g.node(green))
        n.addChildNode(s.node(snow))
        n.simdScale = V3(repeating: scale)
        return n
    }

    static func bareTree(bark: SCNMaterial, scale: Float = 1, seed: UInt64 = 11) -> SCNNode {
        let n = SCNNode()
        var rng = RNG(seed)
        let b = MeshBuilder()
        b.addCylinder(from: V3(0, 0, 0), to: V3(0, 3.0, 0), r1: 0.18, r2: 0.08, sides: 7)
        for _ in 0..<7 {
            let a = rng.range(0, 2 * Float.pi)
            let s = V3(0, rng.range(1.6, 2.8), 0)
            let e = s + V3(cos(a) * 1.1, rng.range(0.7, 1.4), sin(a) * 1.1)
            b.addTube([s, e], radii: [0.06, 0.012], sides: 5)
        }
        n.addChildNode(b.node(bark))
        n.simdScale = V3(repeating: scale)
        return n
    }

    static func lampPost(pole: SCNMaterial, glow: SCNMaterial, armDir: Float) -> SCNNode {
        let n = SCNNode()
        let b = MeshBuilder()
        b.addTube([V3(0, 0, 0), V3(0, 5.0, 0)], radii: [0.09, 0.05], sides: 8)
        b.addTube([V3(0, 5.0, 0), V3(armDir * 0.5, 5.35, 0), V3(armDir * 1.0, 5.25, 0)], radii: [0.04, 0.035, 0.035], sides: 6)
        n.addChildNode(b.node(pole))
        let head = MeshBuilder()
        head.addEllipsoid(center: V3(armDir * 1.0, 5.15, 0), radii: V3(0.22, 0.12, 0.22), segments: 12, rings: 6)
        n.addChildNode(head.node(glow, name: "lampHead"))
        return n
    }
}
