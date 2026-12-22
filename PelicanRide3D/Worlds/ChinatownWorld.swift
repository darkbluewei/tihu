import SceneKit
import AppKit
import simd

/// 唐人街: paifang gate, arcaded shophouses (骑楼), lantern strings, neon signs; warm lantern + cool neon light.
final class ChinatownWorld: World {
    init() { super.init(id: .chinatown) }

    override func build() {
        chunkLength = 48
        speed = 4.8
        skySpec = SkySpec(top: rgb(0.03, 0.04, 0.12), horizon: rgb(0.20, 0.10, 0.18), bottom: rgb(0.05, 0.03, 0.06),
                          stars: 0.6, clouds: 0.25, cloudColor: rgb(0.25, 0.15, 0.30))
        fogColor = rgb(0.13, 0.07, 0.10)
        fogStart = 15; fogEnd = 95; fogExp = 1.5
        iblIntensity = 0.7
        fxName = "fx_warm"

        addSun(color: rgb(0.45, 0.52, 0.85), intensity: 380, toward: V3(0.3, 0.8, 0.5), shadow: true)
        addLight(.ambient, color: rgb(0.40, 0.28, 0.45), intensity: 220, role: .ambient)
        addLight(.omni, color: rgb(1.0, 0.58, 0.28), intensity: 3500, role: .accent, at: V3(-3, 5, -4), range: 24)
        addLight(.omni, color: rgb(1.0, 0.58, 0.28), intensity: 3500, role: .accent, at: V3(3, 5, -13), range: 24)
        addLight(.omni, color: rgb(0.2, 0.9, 1.0), intensity: 2800, role: .accent, at: V3(-4.5, 4, 3), range: 18)
        addLight(.omni, color: rgb(1.0, 0.2, 0.7), intensity: 2800, role: .accent, at: V3(4.5, 4, -8), range: 18)

        let L = chunkLength
        let roadMat = M.textured(TexKit.asphalt(512, lines: true, base: 0.10), repeatX: 1, repeatY: CGFloat(L / 8), rough: 0.22, metal: 0.15)
        let paveMat = M.textured(TexKit.slabs(256, cols: 3, rows: 6, base: (0.35, 0.33, 0.32), mortar: (0.15, 0.14, 0.14)),
                                 repeatX: 1, repeatY: CGFloat(L / 3), rough: 0.6)
        let redMat = M.pbr(rgb(0.62, 0.08, 0.07), rough: 0.5)
        let darkMat = M.pbr(rgb(0.10, 0.08, 0.07), rough: 0.7)
        let roofMat = M.pbr(rgb(0.05, 0.35, 0.28), metal: 0.2, rough: 0.35)
        roofMat.isDoubleSided = true
        let goldMat = M.pbr(rgb(0.95, 0.72, 0.20), metal: 1, rough: 0.3)
        let lanternMat = M.glow(rgb(1.0, 0.18, 0.08), intensity: 1.6)
        let tasselMat = M.glow(rgb(1.0, 0.78, 0.25), intensity: 1.2)
        let cableMat = M.pbr(rgb(0.05, 0.05, 0.05), rough: 0.8)
        let glowTex = TexKit.glow(128)
        let wallColors: [V3] = [V3(0.55, 0.18, 0.14), V3(0.80, 0.70, 0.50), V3(0.20, 0.45, 0.38), V3(0.70, 0.40, 0.22)]
        let heights: [[Float]] = [[13, 16, 12, 15], [15, 12, 16, 13]]

        let proto = SCNNode()
        proto.addChildNode(makePlane(width: 8, length: L, at: V3(0, 0, 0), roadMat))
        for s: Float in [-1, 1] {
            proto.addChildNode(makePlane(width: 3, length: L, at: V3(s * 5.5, 0.1, 0), paveMat))
        }

        let columns = MeshBuilder()
        let upperB = MeshBuilder()
        var rng = RNG(99)
        let signChars = ["茶", "酒", "麵", "福", "龍", "藥", "金", "吉"]
        let signColors: [NSColor] = [rgb(1, 0.15, 0.15), rgb(0.1, 0.9, 1.0), rgb(1.0, 0.2, 0.75), rgb(0.3, 1.0, 0.4)]
        var signIndex = 0

        for (si, s) in ([Float(-1), Float(1)]).enumerated() {
            for i in 0..<4 {
                let z = -18 + 12 * Float(i)
                let h = heights[si][i]
                let wc = wallColors[(i + si * 2) % wallColors.count]
                // upper block overhangs the pavement (arcade above columns)
                let pair = TexKit.windows(w: 256, h: 512, cols: 5, rows: max(Int((h - 4.2) / 2.6), 2), litProb: 0.55,
                                          palette: [V3(1.0, 0.75, 0.40), V3(1.0, 0.55, 0.25), V3(0.9, 0.9, 0.7)],
                                          wall: wc * 0.55, seed: i * 7 + si * 3 + 1)
                let facade = M.litFacade(pair, emission: 1.3)
                let upperH = h - 4.2
                let blockColor = NSColor(srgbRed: CGFloat(wc.x * 0.5), green: CGFloat(wc.y * 0.5), blue: CGFloat(wc.z * 0.5), alpha: 1)
                let blockY: Float = 4.2 + upperH / 2
                let block = makeBox(V3(9.0, upperH, 11.4), at: V3(s * 9.5, blockY, z), M.pbr(blockColor, rough: 0.9))
                proto.addChildNode(block)
                let fp = makeScreen(width: 11.0, height: upperH - 0.2, at: V3(s * 4.98, 4.2 + upperH / 2, z), facade)
                fp.simdEulerAngles = V3(0, s > 0 ? -Float.pi / 2 : Float.pi / 2, 0)
                proto.addChildNode(fp)
                upperB.addBox(center: V3(s * 10.5, 2.1, z), size: V3(7.0, 4.2, 11.4))

                // lit shop front under the arcade
                let shopPair = TexKit.windows(w: 256, h: 64, cols: 4, rows: 1, litProb: 0.95,
                                              palette: [V3(1.0, 0.7, 0.35), V3(1.0, 0.85, 0.5)], wall: V3(0.15, 0.08, 0.06), seed: i + si * 11)
                let shop = M.litFacade(shopPair, emission: 1.5)
                let sp = makeScreen(width: 10.4, height: 3.0, at: V3(s * 6.97, 1.8, z), shop)
                sp.simdEulerAngles = V3(0, s > 0 ? -Float.pi / 2 : Float.pi / 2, 0)
                proto.addChildNode(sp)

                // vertical neon sign hanging off the facade
                let ch = signChars[signIndex % signChars.count]
                let col = signColors[signIndex % signColors.count]
                signIndex += 1
                let img = TexKit.text(ch, w: 128, h: 384, fontSize: 96, fg: col, bg: rgb(0.03, 0.02, 0.05))
                let signMat = M.unlitTexture(img, intensity: 1.5)
                let sign = makeScreen(width: 0.9, height: 2.7, at: V3(s * 4.55, 5.6 + Float(i % 2) * 1.3, z + rng.range(-2, 2)), signMat)
                proto.addChildNode(sign)
            }
            var cz: Float = -22
            while cz <= 22 {
                columns.addCylinder(from: V3(s * 5.3, 0, cz), to: V3(s * 5.3, 4.3, cz), r1: 0.28, sides: 12)
                cz += 4
            }
        }
        proto.addChildNode(columns.node(redMat))
        proto.addChildNode(upperB.node(darkMat))

        // lantern strings across the street
        let cables = MeshBuilder(), lanterns = MeshBuilder(), tassels = MeshBuilder()
        for k in 0..<8 {
            let z = -22 + 6 * Float(k)
            var pts: [V3] = []
            for j in 0...8 {
                let t = Float(j) / 8
                let x = lerpF(-5.2, 5.2, t)
                let y = 8.5 - 0.9 * sin(t * Float.pi)
                pts.append(V3(x, y, z))
            }
            cables.addTube(pts, radii: [0.02], sides: 4)
            for j in 0..<6 {
                let t = (Float(j) + 0.5) / 6
                let x = lerpF(-5.2, 5.2, t)
                let y = 8.5 - 0.9 * sin(t * Float.pi) - 0.45
                lanterns.addEllipsoid(center: V3(x, y, z), radii: V3(0.30, 0.38, 0.30), segments: 10, rings: 6)
                tassels.addBox(center: V3(x, y - 0.5, z), size: V3(0.05, 0.25, 0.05))
                tassels.addBox(center: V3(x, y + 0.4, z), size: V3(0.18, 0.06, 0.18))
            }
            let pool = makeScreen(width: 7, height: 7, at: V3(0, 0.03, z), M.additive(glowTex, rgb(1.0, 0.45, 0.15), intensity: 0.6))
            pool.simdEulerAngles = V3(-Float.pi / 2, 0, 0)
            proto.addChildNode(pool)
        }
        proto.addChildNode(cables.node(cableMat))
        proto.addChildNode(lanterns.node(lanternMat))
        proto.addChildNode(tassels.node(tasselMat))

        // paifang gate
        let gate = SCNNode()
        let gb = MeshBuilder()
        for s: Float in [-1, 1] {
            gb.addCylinder(from: V3(s * 4.0, 0, 0), to: V3(s * 4.0, 7.2, 0), r1: 0.38, sides: 14)
            gb.addBox(center: V3(s * 4.0, 0.2, 0), size: V3(1.0, 0.4, 1.0))
        }
        gb.addBox(center: V3(0, 6.6, 0), size: V3(8.8, 0.7, 0.8))
        gb.addBox(center: V3(0, 5.6, 0), size: V3(8.4, 0.35, 0.5))
        gate.addChildNode(gb.node(redMat))
        let roof1 = MeshBuilder()
        roof1.addGableRoof(center: .zero, width: 2.6, depth: 10.4, height: 1.1, overhang: 0.5, tile: 1.2)
        let r1 = roof1.node(roofMat)
        r1.simdPosition = V3(0, 7.0, 0)
        r1.simdEulerAngles = V3(0, Float.pi / 2, 0)
        gate.addChildNode(r1)
        let roof2 = MeshBuilder()
        roof2.addGableRoof(center: .zero, width: 2.0, depth: 6.0, height: 1.0, overhang: 0.45, tile: 1.2)
        let r2 = roof2.node(roofMat)
        r2.simdPosition = V3(0, 8.3, 0)
        r2.simdEulerAngles = V3(0, Float.pi / 2, 0)
        gate.addChildNode(r2)
        let plaqueImg = TexKit.text("唐人街", w: 512, h: 160, fontSize: 112, fg: rgb(1.0, 0.82, 0.30), bg: rgb(0.45, 0.04, 0.05))
        let plaqueMat = M.unlitTexture(plaqueImg, intensity: 1.1)
        for z: Float in [0.45, -0.45] {
            let pl = makeScreen(width: 4.4, height: 1.3, at: V3(0, 6.6, z), plaqueMat)
            if z < 0 { pl.simdEulerAngles = V3(0, Float.pi, 0) }
            gate.addChildNode(pl)
        }
        let trim = MeshBuilder()
        trim.addBox(center: V3(0, 7.55, 0), size: V3(0.2, 0.2, 10.6))
        gate.addChildNode(trim.node(goldMat))
        proto.addChildNode(gate)

        assemble(proto)

        let sparks = SCNNode()
        sparks.simdPosition = V3(0, 1, -10)
        sparks.addParticleSystem(Particles.sparks(color: rgb(1.0, 0.6, 0.25)))
        fixed.addChildNode(sparks)
    }
}
