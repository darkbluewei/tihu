import SceneKit
import AppKit
import simd

/// 江南小镇: whitewashed walls, dark tile roofs, stone arch bridge, willows, wupeng boats, morning mist.
final class JiangnanWorld: World {
    init() { super.init(id: .jiangnan) }

    override func build() {
        chunkLength = 48
        speed = 5.2
        skySpec = SkySpec(top: rgb(0.42, 0.60, 0.86), horizon: rgb(0.93, 0.94, 0.92), bottom: rgb(0.78, 0.82, 0.80),
                          stars: 0, clouds: 0.55, cloudColor: .white)
        fogColor = rgb(0.86, 0.90, 0.92)
        fogStart = 16; fogEnd = 115; fogExp = 1.6
        iblIntensity = 1.0
        fxName = "fx_day"
        let sunDir = simd_normalize(V3(-0.45, 0.55, -0.75))
        sunToward = sunDir
        sunGlow = 0.8

        addSun(color: rgb(1.0, 0.93, 0.80), intensity: 2000, toward: sunDir)
        addLight(.ambient, color: rgb(0.80, 0.88, 1.0), intensity: 420, role: .ambient)

        let L = chunkLength
        // materials
        let roadMat = M.textured(TexKit.slabs(512, cols: 4, rows: 8, base: (0.52, 0.54, 0.55), mortar: (0.28, 0.29, 0.30)),
                                 repeatX: 1, repeatY: CGFloat(L / 6), rough: 0.78)
        let yardMat = M.textured(TexKit.slabs(512, cols: 4, rows: 4, base: (0.60, 0.60, 0.58), mortar: (0.33, 0.33, 0.33)),
                                 repeatX: 2.4, repeatY: CGFloat(L / 4.5), rough: 0.85)
        let wallMat = M.pbr(rgb(0.93, 0.93, 0.90), rough: 0.92)
        let roofMat = M.textured(TexKit.roofTiles(256), rough: 0.7)
        roofMat.isDoubleSided = true
        let woodMat = M.pbr(rgb(0.22, 0.14, 0.09), rough: 0.6)
        let capMat = M.pbr(rgb(0.15, 0.16, 0.18), rough: 0.6)
        let stoneMat = M.pbr(rgb(0.70, 0.70, 0.67), rough: 0.9)
        let lanternMat = M.glow(rgb(0.95, 0.12, 0.08), intensity: 1.0)
        let barkMat = M.pbr(rgb(0.25, 0.19, 0.14), rough: 0.9)
        let leafMat = M.pbr(Season.spring.leafColor, rough: 0.7)
        leafMat.isDoubleSided = true
        leaf(leafMat)
        let grassMat = M.pbr(Season.spring.grassColor, rough: 0.95)
        grass(grassMat)
        let snowMat = M.pbr(rgb(0.96, 0.97, 1.0), rough: 0.9)
        snow(snowMat)
        let waterMat = M.water(color: rgb(0.20, 0.38, 0.40), rough: 0.05, waveAmp: 0.05, repeatX: 3, repeatY: CGFloat(L / 6))

        let proto = SCNNode()
        proto.addChildNode(makePlane(width: 6, length: L, at: V3(0, 0, 0), roadMat))
        proto.addChildNode(makePlane(width: 11, length: L, at: V3(8.5, 0, 0), yardMat))
        proto.addChildNode(makePlane(width: 2, length: L, at: V3(-4, 0.001, 0), grassMat))
        proto.addChildNode(makePlane(width: 7.4, length: L, at: V3(-16.3, 0, 0), grassMat))
        proto.addChildNode(makePlane(width: 6.5, length: L, at: V3(-8.8, -0.55, 0), waterMat, segs: (8, 48)))

        // stone embankments
        let banks = MeshBuilder()
        banks.addBox(center: V3(-5.3, -0.15, 0), size: V3(0.6, 0.9, L))
        banks.addBox(center: V3(-12.3, -0.15, 0), size: V3(0.6, 0.9, L))
        proto.addChildNode(banks.node(stoneMat))

        // houses along the street
        let wallB = MeshBuilder(), roofB = MeshBuilder(), snowRoofB = MeshBuilder()
        let woodB = MeshBuilder(), capB = MeshBuilder(), lanternB = MeshBuilder(), stoneB = MeshBuilder()
        func house(x: Float, z: Float, w: Float, sx: Float, h: Float, facing: Float, windows: Bool) {
            wallB.addBox(center: V3(x, h / 2, z), size: V3(sx, h, w))
            roofB.addGableRoof(center: V3(x, h, z), width: sx, depth: w, height: 1.8, overhang: 0.5, tile: 0.8)
            snowRoofB.addGableRoof(center: V3(x, h + 0.06, z), width: sx, depth: w, height: 1.8, overhang: 0.52, tile: 3)
            for e: Float in [-1, 1] {
                for i in 0..<3 {
                    let fi = Float(i)
                    wallB.addBox(center: V3(x, h + 0.28 + fi * 0.55, z + e * (w / 2 - 0.16)), size: V3(sx * 0.9 - fi * 1.4, 0.55, 0.32))
                    capB.addBox(center: V3(x, h + 0.58 + fi * 0.55, z + e * (w / 2 - 0.16)), size: V3(sx * 0.9 - fi * 1.4 + 0.1, 0.07, 0.4))
                }
            }
            if windows {
                let fx = x + facing * (sx / 2 + 0.03)
                for k: Float in [-1, 1] {
                    let wz = z + k * w * 0.24
                    woodB.addBox(center: V3(fx, 3.0, wz), size: V3(0.10, 1.1, 1.3))
                    woodB.addBox(center: V3(fx + facing * 0.02, 3.0, wz), size: V3(0.12, 0.05, 1.3))
                    woodB.addBox(center: V3(fx + facing * 0.02, 3.0, wz), size: V3(0.12, 1.1, 0.05))
                }
                woodB.addBox(center: V3(fx, 1.1, z), size: V3(0.12, 2.2, 1.4))
                stoneB.addBox(center: V3(fx + facing * 0.3, 0.1, z), size: V3(0.6, 0.2, 1.9))
                for k: Float in [-1, 1] {
                    lanternB.addEllipsoid(center: V3(fx + facing * 0.3, 2.75, z + k * 1.1), radii: V3(0.2, 0.26, 0.2), segments: 10, rings: 6)
                }
            }
        }
        let widths: [Float] = [8, 9, 8, 9, 9]
        var zc = -L / 2
        for w in widths {
            let z = zc + w / 2 + 0.5
            zc += w + 1
            house(x: 8.3, z: z, w: w, sx: 6.0, h: 4.2, facing: -1, windows: true)
        }
        // smaller houses across the canal
        house(x: -17.5, z: -12, w: 7, sx: 4.5, h: 3.2, facing: 1, windows: false)
        house(x: -17.5, z: 12, w: 8, sx: 4.5, h: 3.4, facing: 1, windows: false)

        proto.addChildNode(wallB.node(wallMat))
        proto.addChildNode(roofB.node(roofMat))
        proto.addChildNode(snowRoofB.node(snowMat))
        proto.addChildNode(woodB.node(woodMat))
        proto.addChildNode(capB.node(capMat))
        proto.addChildNode(lanternB.node(lanternMat))
        proto.addChildNode(stoneB.node(stoneMat))

        // stone arch bridge across the canal at the middle of the chunk
        let bridge = MeshBuilder()
        let span: Float = 6.6, rise: Float = 1.7
        let Rr = (span * span) / (8 * rise) + rise / 2
        let cy = 0.3 + rise - Rr
        let th0 = asin(min((0.3 - cy) / Rr, 0.99))
        let cx: Float = -8.8
        let steps = 18
        for i in 0..<steps {
            let t = th0 + (Float.pi - 2 * th0) * (Float(i) + 0.5) / Float(steps)
            let px: Float = cx + Rr * cos(t)
            let py: Float = cy + Rr * sin(t)
            let p = V3(px, py, 0)
            bridge.addBox(center: p, size: V3(0.9, 0.38, 2.7), rotation: quatZ(t + Float.pi / 2))
            for s: Float in [-1, 1] {
                let rr2: Float = Rr + 0.3
                let qx: Float = cx + rr2 * cos(t)
                let qy: Float = cy + rr2 * sin(t)
                let q = V3(qx, qy, s * 1.25)
                bridge.addBox(center: q, size: V3(0.9, 0.2, 0.14), rotation: quatZ(t + Float.pi / 2))
            }
        }
        proto.addChildNode(bridge.node(stoneMat))

        // willows along the near bank
        let willow = Props.willow(leaf: leafMat, bark: barkMat)
        for k in 0..<4 {
            let w = willow.clone()
            w.simdPosition = V3(-4.0, 0, -18 + Float(k) * 12)
            w.simdEulerAngles = V3(0, Float(k) * 0.9, 0)
            proto.addChildNode(w)
        }

        // wupeng boats
        for (x, z) in [(Float(-8.3), Float(-12)), (Float(-9.3), Float(15))] {
            let boat = SCNNode()
            let hull = MeshBuilder()
            let (hp, hr) = MeshBuilder.spline([V3(0, 0, -2.0), V3(0, 0, -1.0), V3(0, 0, 1.0), V3(0, 0, 2.0)], [0.05, 0.42, 0.42, 0.05], samples: 4)
            hull.addTube(hp, radii: hr, sides: 12, flatten: 0.5, ref: V3(1, 0, 0))
            boat.addChildNode(hull.node(woodMat))
            let canopy = MeshBuilder()
            canopy.addEllipsoid(center: V3(0, 0.1, 0), radii: V3(0.4, 0.42, 1.2), segments: 14, rings: 8, lat: 0...0.5)
            boat.addChildNode(canopy.node(capMat))
            boat.simdPosition = V3(x, -0.40, z)
            proto.addChildNode(boat)
        }

        assemble(proto)

        // far hills + drifting mist
        let hills = MeshBuilder()
        hills.addEllipsoid(center: V3(-55, -6, -135), radii: V3(70, 26, 30), segments: 20, rings: 10)
        hills.addEllipsoid(center: V3(40, -8, -150), radii: V3(80, 30, 30), segments: 20, rings: 10)
        let hillMat = M.pbr(rgb(0.52, 0.62, 0.58), rough: 1)
        grass(hillMat)
        fixed.addChildNode(hills.node(hillMat))
        let mist = SCNNode()
        mist.simdPosition = V3(0, 1.2, -8)
        mist.addParticleSystem(Particles.mist(color: rgb(1, 1, 1, 0.10)))
        fixed.addChildNode(mist)
    }
}
