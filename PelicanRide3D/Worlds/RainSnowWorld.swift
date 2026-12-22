import SceneKit
import AppKit
import simd

/// 雨夜雪景: wet reflective road, street lamps with volumetric-looking cones, snowy roofs, rain + snow particles.
final class RainSnowWorld: World {
    init() { super.init(id: .rainSnow) }

    override func build() {
        chunkLength = 48
        speed = 4.4
        alwaysSnow = true
        skySpec = SkySpec(top: rgb(0.03, 0.04, 0.09), horizon: rgb(0.17, 0.19, 0.26), bottom: rgb(0.06, 0.07, 0.10),
                          stars: 0, clouds: 0.8, cloudColor: rgb(0.14, 0.16, 0.22))
        fogColor = rgb(0.12, 0.14, 0.20)
        fogStart = 12; fogEnd = 80; fogExp = 1.4
        iblIntensity = 0.8
        fxName = "fx_cold"

        addSun(color: rgb(0.50, 0.60, 1.0), intensity: 520, toward: V3(0.4, 0.8, 0.3), shadow: true)
        addLight(.ambient, color: rgb(0.30, 0.38, 0.60), intensity: 260, role: .ambient)
        for (x, z) in [(Float(-4.2), Float(-6)), (Float(4.2), Float(-18)), (Float(-4.2), Float(6)), (Float(4.2), Float(-30))] {
            addLight(.omni, color: rgb(1.0, 0.82, 0.55), intensity: 3000, role: .accent, at: V3(x, 5, z), range: 17)
        }

        let L = chunkLength
        let roadMat = M.textured(TexKit.asphalt(512, lines: false, base: 0.06), repeatX: 1, repeatY: CGFloat(L / 7), rough: 0.06, metal: 0.0)
        roadMat.normal.contents = TexKit.waterNormal(256)
        roadMat.normal.intensity = 0.25
        M.tile(roadMat, 2, CGFloat(L / 3.5))
        let snowMat = M.pbr(rgb(0.93, 0.95, 1.0), rough: 0.85)
        snow(snowMat)
        let brickMat = M.textured(TexKit.bricks(256, base: (0.45, 0.20, 0.15), mortar: (0.28, 0.27, 0.26)),
                                  repeatX: 3, repeatY: 3, rough: 0.9)
        let poleMat = M.pbr(rgb(0.08, 0.09, 0.10), metal: 0.6, rough: 0.4)
        let lampGlow = M.glow(rgb(1.0, 0.86, 0.60), intensity: 2.0)
        let coneMat = M.additive(TexKit.glow(64), rgb(1.0, 0.82, 0.55), intensity: 0.12)
        coneMat.blendMode = .add
        let streakMat = M.additive(TexKit.streak(32, 256), rgb(1.0, 0.8, 0.5), intensity: 0.55)
        let barkMat = M.pbr(rgb(0.16, 0.12, 0.10), rough: 0.95)
        let firMat = M.pbr(rgb(0.07, 0.22, 0.14), rough: 0.9)
        let carMat = M.pbr(rgb(0.55, 0.06, 0.08), metal: 0.5, rough: 0.25)
        let glassMat = M.pbr(rgb(0.04, 0.06, 0.09), metal: 0.8, rough: 0.05)

        let proto = SCNNode()
        proto.addChildNode(makePlane(width: 7, length: L, at: V3(0, 0, 0), roadMat))
        for s: Float in [-1, 1] {
            proto.addChildNode(makePlane(width: 2.6, length: L, at: V3(s * 4.8, 0.08, 0), snowMat))
        }

        // brick row-houses with snowy flat roofs
        let wallB = MeshBuilder(), snowB = MeshBuilder()
        var rng = RNG(31)
        for (si, s) in ([Float(-1), Float(1)]).enumerated() {
            for i in 0..<4 {
                let z = -18 + 12 * Float(i)
                let h = 8 + rng.range(0, 5)
                let pair = TexKit.windows(w: 256, h: 512, cols: 4, rows: max(Int(h / 2.6), 2), litProb: 0.5,
                                          palette: [V3(1.0, 0.78, 0.45), V3(1.0, 0.65, 0.3), V3(0.85, 0.9, 1.0)],
                                          wall: V3(0.32, 0.16, 0.12), seed: i * 5 + si * 17 + 2)
                let facade = M.litFacade(pair, emission: 1.2)
                wallB.addBox(center: V3(s * 10.0, h / 2, z), size: V3(8.0, h, 11.0))
                snowB.addBox(center: V3(s * 10.0, h + 0.18, z), size: V3(8.2, 0.36, 11.2))
                let fp = makeScreen(width: 10.6, height: h - 0.4, at: V3(s * 5.98, h / 2, z), facade)
                fp.simdEulerAngles = V3(0, s > 0 ? -Float.pi / 2 : Float.pi / 2, 0)
                proto.addChildNode(fp)
            }
        }
        proto.addChildNode(wallB.node(brickMat))
        proto.addChildNode(snowB.node(snowMat))

        // lamp posts with cones and reflection streaks
        for k in 0..<4 {
            let side: Float = (k % 2 == 0) ? -1 : 1
            let z = -18 + 12 * Float(k)
            let lamp = Props.lampPost(pole: poleMat, glow: lampGlow, armDir: -side)
            lamp.simdPosition = V3(side * 4.2, 0.08, z)
            proto.addChildNode(lamp)
            let cone = SCNCone(topRadius: 0.2, bottomRadius: 2.3, height: 5.0)
            cone.firstMaterial = coneMat
            let cn = SCNNode(geometry: cone)
            cn.simdPosition = V3(side * 4.2 - side * 1.0, 2.6, z)
            cn.castsShadow = false
            proto.addChildNode(cn)
            let st = makeScreen(width: 2.2, height: 11, at: V3(side * 3.2, 0.03, z), streakMat)
            st.simdEulerAngles = V3(-Float.pi / 2, 0, 0)
            proto.addChildNode(st)
        }

        // bare trees, snowy firs, parked cars
        for k in 0..<3 {
            let t = Props.bareTree(bark: barkMat, scale: 1.2, seed: UInt64(k + 4))
            t.simdPosition = V3(k % 2 == 0 ? 3.9 : -3.9, 0.08, -15 + Float(k) * 15)
            proto.addChildNode(t)
        }
        for k in 0..<2 {
            let f = Props.fir(green: firMat, snow: snowMat, scale: 1.1)
            f.simdPosition = V3(k == 0 ? 5.4 : -5.4, 0.08, -4 + Float(k) * 18)
            proto.addChildNode(f)
        }
        for (x, z) in [(Float(3.4), Float(-9)), (Float(-3.4), Float(14))] {
            let car = SCNNode()
            let body = MeshBuilder()
            body.addBox(center: V3(0, 0.55, 0), size: V3(1.7, 0.7, 4.0))
            let cab = MeshBuilder()
            cab.addBox(center: V3(0, 1.1, 0.2), size: V3(1.5, 0.5, 2.0))
            let roofSnow = MeshBuilder()
            roofSnow.addBox(center: V3(0, 1.38, 0.2), size: V3(1.55, 0.1, 2.05))
            roofSnow.addBox(center: V3(0, 0.93, 0), size: V3(1.74, 0.07, 4.05))
            car.addChildNode(body.node(carMat))
            car.addChildNode(cab.node(glassMat))
            car.addChildNode(roofSnow.node(snowMat))
            car.simdPosition = V3(x, 0.1, z)
            proto.addChildNode(car)
        }
        assemble(proto)

        // rain + snow
        let weather = SCNNode()
        weather.simdPosition = V3(0, 13, -4)
        weather.addParticleSystem(Particles.rain())
        weather.addParticleSystem(Particles.snow(rate: 110))
        fixed.addChildNode(weather)
    }
}
