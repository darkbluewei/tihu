import SceneKit
import AppKit
import simd

/// 赛博朋克都市: neon towers, hovering billboards, steam pipes, flying cars, dense magenta fog.
final class CyberpunkWorld: World {
    private var cars: [(SCNNode, Float, Float)] = []   // node, z-speed, lane x

    init() { super.init(id: .cyberpunk) }

    override func build() {
        chunkLength = 48
        speed = 6.2
        skySpec = SkySpec(top: rgb(0.02, 0.0, 0.08), horizon: rgb(0.38, 0.05, 0.38), bottom: rgb(0.05, 0.0, 0.10),
                          stars: 0.3, clouds: 0.7, cloudColor: rgb(0.30, 0.08, 0.40))
        fogColor = rgb(0.20, 0.05, 0.26)
        fogStart = 10; fogEnd = 90; fogExp = 1.3
        iblIntensity = 1.1
        fxName = "fx_neon"

        addSun(color: rgb(0.45, 0.45, 0.90), intensity: 300, toward: V3(-0.3, 0.9, 0.4), shadow: false)
        addLight(.ambient, color: rgb(0.28, 0.18, 0.45), intensity: 260, role: .ambient)
        addLight(.omni, color: rgb(1.0, 0.10, 0.75), intensity: 6000, role: .accent, at: V3(-5, 4, -6), range: 30)
        addLight(.omni, color: rgb(0.10, 0.80, 1.0), intensity: 6000, role: .accent, at: V3(5, 5, -14), range: 30)
        addLight(.omni, color: rgb(0.50, 0.20, 1.0), intensity: 3000, role: .accent, at: V3(0, 9, -3), range: 26)
        addLight(.omni, color: rgb(1.0, 0.60, 0.20), intensity: 2500, role: .accent, at: V3(4, 3, 4), range: 18)

        let L = chunkLength
        let roadMat = M.textured(TexKit.asphalt(512, lines: true, base: 0.05), repeatX: 1, repeatY: CGFloat(L / 10), rough: 0.12, metal: 0.55)
        let glassMat = M.pbr(rgb(0.03, 0.04, 0.08), metal: 1, rough: 0.07)
        let pipeMat = M.pbr(rgb(0.30, 0.31, 0.34), metal: 0.9, rough: 0.35)
        let dark = M.pbr(rgb(0.05, 0.05, 0.07), metal: 0.5, rough: 0.4)
        let cyan = M.glow(rgb(0.1, 0.95, 1.0), intensity: 2.2)
        let magenta = M.glow(rgb(1.0, 0.1, 0.8), intensity: 2.2)
        let amber = M.glow(rgb(1.0, 0.6, 0.15), intensity: 2.0)
        let puddleC = M.additive(TexKit.glow(128), rgb(0.1, 0.9, 1.0), intensity: 0.8)
        let puddleM = M.additive(TexKit.glow(128), rgb(1.0, 0.1, 0.8), intensity: 0.8)

        let proto = SCNNode()
        proto.addChildNode(makePlane(width: 10, length: L, at: V3(0, 0, 0), roadMat))
        for s: Float in [-1, 1] {
            proto.addChildNode(makePlane(width: 5, length: L, at: V3(s * 7.5, 0.12, 0), dark))
        }

        // towers
        var rng = RNG(404)
        let neonC = MeshBuilder(), neonM = MeshBuilder(), neonA = MeshBuilder(), mirrorB = MeshBuilder(), pipes = MeshBuilder()
        let palettes: [[V3]] = [[V3(0.3, 0.9, 1.0), V3(0.9, 0.9, 1.0)], [V3(1.0, 0.3, 0.8), V3(1.0, 0.7, 0.9)], [V3(1.0, 0.7, 0.3), V3(0.8, 0.9, 1.0)]]
        for (si, s) in ([Float(-1), Float(1)]).enumerated() {
            for i in 0..<4 {
                let z = -18 + 12 * Float(i)
                let h = 26 + rng.range(0, 34)
                let pair = TexKit.windows(w: 256, h: 512, cols: 6, rows: 18, litProb: 0.45,
                                          palette: palettes[(i + si) % 3], wall: V3(0.07, 0.07, 0.11), seed: i * 3 + si * 13 + 5)
                let facade = M.litFacade(pair, repeatX: 1, repeatY: 1, emission: 1.6)
                facade.metalness.contents = M.num(0.6)
                facade.roughness.contents = M.num(0.2)
                let tower = makeBox(V3(8.6, h, 10.8), at: V3(s * 11.5, h / 2, z), facade)
                M.tile(facade, 1, CGFloat(h / 14))
                proto.addChildNode(tower)
                // setback upper tier
                let h2 = rng.range(6, 14)
                proto.addChildNode(makeBox(V3(6.0, h2, 8.0), at: V3(s * 12.5, h + h2 / 2, z), facade))
                // neon edge strips on the street-facing edges
                for e: Float in [-1, 1] {
                    let strip = V3(0.18, h, 0.18)
                    let c = V3(s * 7.15, h / 2, z + e * 5.4)
                    if (i + si) % 3 == 0 { neonC.addBox(center: c, size: strip) }
                    else if (i + si) % 3 == 1 { neonM.addBox(center: c, size: strip) }
                    else { neonA.addBox(center: c, size: strip) }
                }
                neonC.addBox(center: V3(s * 7.12, 6, z), size: V3(0.12, 0.2, 10.4))
                neonM.addBox(center: V3(s * 7.12, 11, z), size: V3(0.12, 0.2, 10.4))
                // reflective dark glass panels
                mirrorB.addBox(center: V3(s * 7.1, 15, z), size: V3(0.08, 8, 6))
                // vertical steam pipes down the facade
                pipes.addCylinder(from: V3(s * 7.0, 0, z - 4.2), to: V3(s * 7.0, 12, z - 4.2), r1: 0.2, sides: 10)
            }
        }
        proto.addChildNode(neonC.node(cyan))
        proto.addChildNode(neonM.node(magenta))
        proto.addChildNode(neonA.node(amber))
        proto.addChildNode(mirrorB.node(glassMat))

        // horizontal pipes across the street + vents
        for k in 0..<3 {
            let z = -16 + Float(k) * 16
            pipes.addCylinder(from: V3(-7.0, 9.5, z), to: V3(7.0, 9.5, z), r1: 0.28, sides: 10)
            pipes.addCylinder(from: V3(-7.0, 10.3, z), to: V3(7.0, 10.3, z), r1: 0.15, sides: 8)
        }
        proto.addChildNode(pipes.node(pipeMat))
        for k in 0..<2 {
            let z = -12 + Float(k) * 24
            for s: Float in [-1, 1] {
                let vent = SCNNode()
                vent.name = "vent"
                vent.simdPosition = V3(s * 5.4, 0.15, z)
                let g = SCNCylinder(radius: 0.4, height: 0.12)
                g.firstMaterial = dark
                vent.addChildNode(SCNNode(geometry: g))
                proto.addChildNode(vent)
            }
        }

        // hovering billboards
        let slogans = ["NEON", "未来", "電脑", "AI·LIFE", "夜城", "SYNTH"]
        let bgColors: [NSColor] = [rgb(0.05, 0.0, 0.25), rgb(0.25, 0.0, 0.20), rgb(0.0, 0.12, 0.25)]
        let fgColors: [NSColor] = [rgb(0.2, 1.0, 1.0), rgb(1.0, 0.3, 0.85), rgb(1.0, 0.85, 0.3)]
        for k in 0..<6 {
            let img = TexKit.text(slogans[k], w: 512, h: 256, fontSize: 120, fg: fgColors[k % 3], bg: bgColors[(k + 1) % 3])
            let mat = M.unlitTexture(img, intensity: 1.6)
            let board = makeScreen(width: 6.2, height: 3.1, at: V3(0, 0, 0), mat)
            let holder = SCNNode()
            holder.name = "hover"
            let side: Float = k % 2 == 0 ? -1 : 1
            holder.simdPosition = V3(side * 6.2, 9 + Float(k % 3) * 2.5, -22 + Float(k) * 8)
            board.simdEulerAngles = V3(0, side * -0.5, 0)
            holder.addChildNode(board)
            proto.addChildNode(holder)
        }
        for k in 0..<4 {
            let pz = -18 + Float(k) * 12
            let p = makeScreen(width: 6, height: 6, at: V3(Float(k % 2 == 0 ? -1 : 1) * 2.0, 0.03, pz), k % 2 == 0 ? puddleM : puddleC)
            p.simdEulerAngles = V3(-Float.pi / 2, 0, 0)
            proto.addChildNode(p)
        }
        assemble(proto)

        forEachNamed("hover") { n in
            let up = SCNAction.moveBy(x: 0, y: 0.6, z: 0, duration: 2.4)
            up.timingMode = .easeInEaseOut
            n.runAction(SCNAction.repeatForever(SCNAction.sequence([up, up.reversed()])))
        }
        forEachNamed("vent") { n in
            n.addParticleSystem(Particles.steam())
        }

        // flying cars on sky lanes
        let carBody = MeshBuilder()
        carBody.addBox(center: .zero, size: V3(1.6, 0.4, 3.6))
        carBody.addEllipsoid(center: V3(0, 0.3, 0.2), radii: V3(0.7, 0.3, 1.2), segments: 10, rings: 6)
        let headlights = MeshBuilder()
        headlights.addBox(center: V3(-0.5, 0, -1.82), size: V3(0.3, 0.12, 0.05))
        headlights.addBox(center: V3(0.5, 0, -1.82), size: V3(0.3, 0.12, 0.05))
        let tail = MeshBuilder()
        tail.addBox(center: V3(0, 0, 1.82), size: V3(1.4, 0.1, 0.05))
        for k in 0..<7 {
            let car = SCNNode()
            car.addChildNode(carBody.node(dark))
            car.addChildNode(headlights.node(M.glow(rgb(1, 0.95, 0.8), intensity: 2.5)))
            car.addChildNode(tail.node(k % 2 == 0 ? magenta : cyan))
            let laneX = Float(k % 2 == 0 ? -1 : 1) * (9 + Float(k % 3) * 4)
            let y = 16 + Float(k % 4) * 5
            let dir: Float = k % 2 == 0 ? 1 : -1
            car.simdPosition = V3(laneX, y, Float(k) * 28 - 90)
            if dir > 0 { car.simdEulerAngles = V3(0, Float.pi, 0) }
            fixed.addChildNode(car)
            cars.append((car, dir * (16 + Float(k) * 2), laneX))
        }
        animators.append { [weak self] dt, _ in
            guard let self = self else { return }
            for (node, vz, _) in self.cars {
                var p = node.simdPosition
                p.z += vz * dt
                if p.z > 80 { p.z = -150 }
                if p.z < -150 { p.z = 80 }
                node.simdPosition = p
            }
        }
    }
}
