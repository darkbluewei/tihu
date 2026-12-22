import SceneKit
import AppKit
import simd

/// 海滨: sandy beach, rocks, lighthouse with rotating beam, palms, animated waves, low backlit sun.
final class SeasideWorld: World {
    private var foamMat: SCNMaterial?

    init() { super.init(id: .seaside) }

    override func build() {
        chunkLength = 72
        speed = 5.6
        skySpec = SkySpec(top: rgb(0.22, 0.28, 0.58), horizon: rgb(1.0, 0.58, 0.28), bottom: rgb(0.48, 0.30, 0.36),
                          stars: 0, clouds: 0.75, cloudColor: rgb(1.0, 0.68, 0.58))
        fogColor = rgb(0.95, 0.62, 0.45)
        fogStart = 25; fogEnd = 140; fogExp = 1.4
        iblIntensity = 1.2
        fxName = "fx_dusk"
        let sunDir = simd_normalize(V3(-0.35, 0.14, -0.93))
        sunToward = sunDir
        sunGlow = 1.0

        addSun(color: rgb(1.0, 0.62, 0.30), intensity: 2600, toward: sunDir)
        addLight(.ambient, color: rgb(0.60, 0.48, 0.65), intensity: 380, role: .ambient)

        let L = chunkLength
        let deckMat = M.textured(TexKit.planks(256), repeatX: 1, repeatY: CGFloat(L / 3), rough: 0.7)
        let sandMat = M.textured(TexKit.grayNoise(256, base: 0.8, amp: 0.15, freq: 12), repeatX: 4, repeatY: CGFloat(L / 4),
                                 rough: 0.95, normal: TexKit.sandNormal(256), normalScale: 0.7)
        sandMat.diffuse.contents = rgb(0.90, 0.78, 0.58)
        M.tile(sandMat, 4, CGFloat(L / 4))
        let grassMat = M.pbr(Season.spring.grassColor, rough: 0.95)
        grass(grassMat)
        let rockMat = M.pbr(rgb(0.30, 0.28, 0.27), rough: 0.9)
        let barkMat = M.pbr(rgb(0.36, 0.26, 0.17), rough: 0.9)
        let palmMat = M.pbr(rgb(0.16, 0.50, 0.20), rough: 0.6)
        palmMat.isDoubleSided = true
        palm(palmMat)
        let white = M.pbr(rgb(0.94, 0.94, 0.92), rough: 0.5)
        let red = M.pbr(rgb(0.80, 0.10, 0.08), rough: 0.5)
        let lampGlass = M.glow(rgb(1.0, 0.85, 0.45), intensity: 3.0)
        let beamMat = M.additive(TexKit.streak(32, 128), rgb(1.0, 0.85, 0.5), intensity: 0.7)
        let snowMat = M.pbr(rgb(0.96, 0.97, 1.0), rough: 0.9)
        snow(snowMat)
        let seaMat = M.water(color: rgb(0.05, 0.25, 0.34), rough: 0.06, waveAmp: 0.22, repeatX: 10, repeatY: CGFloat(L / 6))
        let foam = M.additive(TexKit.foam(256), rgb(1, 1, 1), intensity: 0.8)
        M.tile(foam, 2, CGFloat(L / 10))
        foamMat = foam

        let proto = SCNNode()
        proto.addChildNode(makePlane(width: 6, length: L, at: V3(0, 0, 0), deckMat))
        proto.addChildNode(makePlane(width: 11, length: L, at: V3(-8.5, -0.06, 0), sandMat))
        proto.addChildNode(makePlane(width: 12, length: L, at: V3(9, 0, 0), grassMat))
        proto.addChildNode(makePlane(width: 2.6, length: L, at: V3(-15.3, 0.03, 0), foam))
        proto.addChildNode(makePlane(width: 140, length: L, at: V3(-84, -0.3, 0), seaMat, segs: (60, 72)))
        let curb = MeshBuilder()
        curb.addBox(center: V3(-3.2, 0.1, 0), size: V3(0.4, 0.25, L))
        proto.addChildNode(curb.node(rockMat))

        // palms along the dune edge
        let palmProto = Props.palm(leaf: palmMat, bark: barkMat, seed: 12)
        for k in 0..<8 {
            let p = palmProto.clone()
            p.simdPosition = V3(4.5 + Float(k % 3) * 0.6, 0, -34 + Float(k) * 9)
            p.simdEulerAngles = V3(0, Float(k) * 1.3, 0)
            p.simdScale = V3(repeating: 0.85 + 0.05 * Float(k % 4))
            proto.addChildNode(p)
        }

        // rocks near the shore
        var rng = RNG(77)
        let rocks = MeshBuilder()
        for _ in 0..<10 {
            let c = V3(rng.range(-17, -12), 0.1, rng.range(-34, 34))
            let r = V3(rng.range(0.5, 1.4), rng.range(0.4, 1.0), rng.range(0.5, 1.4))
            let seed = rng.range(0, 10)
            rocks.addEllipsoid(center: c, radii: r, segments: 10, rings: 7,
                               bump: { (d: V3) -> Float in
                                   let a: Float = sin(d.x * 4 + seed)
                                   let b: Float = cos(d.z * 5 + seed)
                                   return 0.25 * a * b
                               })
        }
        proto.addChildNode(rocks.node(rockMat))

        // lighthouse on a rocky islet
        let lh = SCNNode()
        let base = MeshBuilder()
        base.addEllipsoid(center: V3(0, 0, 0), radii: V3(5, 2.2, 5), segments: 16, rings: 8,
                          bump: { (d: V3) -> Float in
                              let a: Float = sin(d.x * 6)
                              let b: Float = cos(d.z * 5)
                              return 0.2 * a * b
                          })
        lh.addChildNode(base.node(rockMat))
        let tw = MeshBuilder(), band = MeshBuilder()
        for i in 0..<5 {
            let y0 = 1.5 + Float(i) * 2.6
            let r0 = 1.5 - Float(i) * 0.12
            let r1 = 1.5 - Float(i + 1) * 0.12
            let tgt = (i % 2 == 0) ? tw : band
            tgt.addCylinder(from: V3(0, y0, 0), to: V3(0, y0 + 2.6, 0), r1: r0, r2: r1, sides: 18)
        }
        lh.addChildNode(tw.node(white))
        lh.addChildNode(band.node(red))
        let gallery = MeshBuilder()
        gallery.addCylinder(from: V3(0, 14.4, 0), to: V3(0, 14.7, 0), r1: 1.35, sides: 18)
        gallery.addCylinder(from: V3(0, 16.4, 0), to: V3(0, 17.5, 0), r1: 1.0, r2: 0.05, sides: 16)
        lh.addChildNode(gallery.node(red))
        let lamp = SCNSphere(radius: 0.7)
        lamp.firstMaterial = lampGlass
        let ln = SCNNode(geometry: lamp)
        ln.simdPosition = V3(0, 15.6, 0)
        lh.addChildNode(ln)
        let beaconRoot = SCNNode()
        beaconRoot.name = "beacon"
        beaconRoot.simdPosition = V3(0, 15.6, 0)
        for a: Float in [0, Float.pi] {
            let b = makeScreen(width: 2.2, height: 30, at: V3(0, 0, 0), beamMat)
            b.simdPivot = simd_float4x4(translation: V3(0, 15, 0))
            b.simdEulerAngles = V3(Float.pi / 2, a, 0)
            beaconRoot.addChildNode(b)
        }
        lh.addChildNode(beaconRoot)
        lh.simdPosition = V3(-38, -0.2, -6)
        proto.addChildNode(lh)

        // beach umbrellas
        let umbrellaCol: [NSColor] = [rgb(0.95, 0.2, 0.2), rgb(0.2, 0.55, 0.95)]
        for k in 0..<2 {
            let u = SCNNode()
            let pole = MeshBuilder()
            pole.addCylinder(from: V3(0, 0, 0), to: V3(0, 2.2, 0), r1: 0.04, sides: 6)
            u.addChildNode(pole.node(white))
            let cone = SCNCone(topRadius: 0.0, bottomRadius: 1.3, height: 0.55)
            cone.firstMaterial = M.pbr(umbrellaCol[k], rough: 0.7)
            let cn = SCNNode(geometry: cone)
            cn.simdPosition = V3(0, 2.4, 0)
            u.addChildNode(cn)
            u.simdPosition = V3(-8 + Float(k) * 2, 0, -14 + Float(k) * 28)
            u.simdEulerAngles = V3(0, 0, 0.12)
            proto.addChildNode(u)
        }
        assemble(proto)

        forEachNamed("beacon") { n in
            n.runAction(SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 8)))
        }
        animators.append { [weak self] _, t in
            self?.foamMat?.transparency = CGFloat(0.55 + 0.35 * sin(t * 0.9))
        }

        let dust = SCNNode()
        dust.simdPosition = V3(0, 3, -10)
        dust.addParticleSystem(Particles.dust(color: rgb(1.0, 0.8, 0.5, 0.8)))
        fixed.addChildNode(dust)
    }
}

extension simd_float4x4 {
    init(translation t: V3) {
        self = matrix_identity_float4x4
        columns.3 = SIMD4<Float>(t.x, t.y, t.z, 1)
    }
}
