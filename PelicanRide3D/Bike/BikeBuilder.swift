import SceneKit
import AppKit
import simd

final class BikeRig {
    let root = SCNNode()
    let frameMat: SCNMaterial
    let rearWheel = SCNNode()
    let frontWheel = SCNNode()
    let chainring = SCNNode()
    let armL = SCNNode()
    let armR = SCNNode()
    let pedalL = SCNNode()
    let pedalR = SCNNode()
    let bell = SCNNode()
    let basket = SCNNode()
    let tailLight = SCNNode()
    var wheelRadius: Float = 0.47
    var gripL = V3(-0.27, 1.17, -0.50)
    var gripR = V3(0.27, 1.17, -0.50)

    static let bb = V3(0, 0.42, 0.10)
    static let crankLen: Float = 0.17

    init(frameMat: SCNMaterial) { self.frameMat = frameMat }
}

enum BikeBuilder {
    static func frameMaterial(color: NSColor) -> SCNMaterial {
        let m = M.pbr(color, metal: 0.85, rough: 0.35)
        m.metalness.contents = TexKit.grayNoise(128, base: 0.8, amp: 0.2, freq: 6)
        m.roughness.contents = TexKit.grayNoise(128, base: 0.34, amp: 0.16, freq: 8)
        m.isDoubleSided = false
        return m
    }

    static func mirrorPath(_ half: [V3]) -> [V3] {
        var out = half
        for p in half.dropLast().reversed() { out.append(V3(-p.x, p.y, p.z)) }
        return out
    }

    static func wheel(radius R: Float, tire: Float, spokes: Int, tireMat: SCNMaterial, rimMat: SCNMaterial) -> SCNNode {
        let w = SCNNode()
        let tg = SCNTorus(ringRadius: CGFloat(R - tire), pipeRadius: CGFloat(tire))
        tg.ringSegmentCount = 56
        tg.pipeSegmentCount = 14
        tg.firstMaterial = tireMat
        let t = SCNNode(geometry: tg)
        t.simdEulerAngles = V3(0, 0, Float.pi / 2)
        w.addChildNode(t)

        let rg = SCNTorus(ringRadius: CGFloat(R - 2 * tire), pipeRadius: 0.012)
        rg.ringSegmentCount = 56
        rg.firstMaterial = rimMat
        let r = SCNNode(geometry: rg)
        r.simdEulerAngles = V3(0, 0, Float.pi / 2)
        w.addChildNode(r)

        let sb = MeshBuilder()
        let L = R - 2 * tire - 0.01
        for i in 0..<spokes {
            let a = 2 * Float.pi * Float(i) / Float(spokes)
            let c = V3(0, cos(a) * L / 2, sin(a) * L / 2)
            sb.addBox(center: c, size: V3(0.006, L, 0.006), rotation: quatX(a))
        }
        sb.addCylinder(from: V3(-0.05, 0, 0), to: V3(0.05, 0, 0), r1: 0.03, sides: 12)
        w.addChildNode(sb.node(rimMat))
        return w
    }

    static func build(style: Part, frameMat: SCNMaterial) -> BikeRig {
        let rig = BikeRig(frameMat: frameMat)
        let R = style.p("wheel", 0.47)
        let tireR = style.p("tire", 0.02)
        let barKind = Int(style.p("bars", 0))
        let drop = style.p("topDrop", 0)
        let suspension = style.p("fork", 0) > 0.5
        let tan = style.p("tan", 0) > 0.5
        let tubeR = style.p("radius", 0.021)
        rig.wheelRadius = R

        let chrome = M.pbr(rgb(0.85, 0.86, 0.9), metal: 1, rough: 0.2)
        let tireMat = M.pbr(tan ? rgb(0.78, 0.68, 0.48) : rgb(0.04, 0.04, 0.05), rough: 0.9)
        let black = M.pbr(rgb(0.05, 0.05, 0.06), metal: 0.3, rough: 0.5)
        let leather = M.pbr(rgb(0.28, 0.16, 0.08), rough: 0.55)

        // MARK: frame
        let bb = BikeRig.bb
        let rearAxle = V3(0, R, 0.75)
        let frontAxle = V3(0, R, -0.75)
        let seatTop = V3(0, 0.98, 0.42)
        let headTop = V3(0, 1.06, -0.50)
        let headBot = V3(0, 0.86, -0.55)
        let seatLow = lerp3(bb, seatTop, 0.55 + drop * 1.2)

        let fb = MeshBuilder()
        func tube(_ a: V3, _ b: V3, _ r: Float) { fb.addCylinder(from: a, to: b, r1: r, sides: 10) }
        tube(bb, seatTop, tubeR)
        tube(V3(0, seatLow.y, seatLow.z), headTop, tubeR)
        tube(bb, headBot, tubeR * 1.2)
        tube(headBot, headTop, tubeR * 1.35)
        for s: Float in [-1, 1] {
            tube(V3(s * 0.06, bb.y, bb.z), V3(s * 0.07, rearAxle.y, rearAxle.z), tubeR * 0.75)
            tube(V3(s * 0.04, seatTop.y - 0.04, seatTop.z), V3(s * 0.07, rearAxle.y, rearAxle.z), tubeR * 0.65)
            let forkTop = V3(s * 0.055, headBot.y + 0.04, headBot.z - 0.015)
            let forkBot = V3(s * 0.07, frontAxle.y, frontAxle.z)
            if suspension {
                let mid = lerp3(forkTop, forkBot, 0.5)
                tube(forkTop, mid, tubeR * 1.2)
                fb.addCylinder(from: mid, to: forkBot, r1: tubeR * 0.7, sides: 8)
            } else {
                tube(forkTop, forkBot, tubeR * 0.8)
            }
        }
        rig.root.addChildNode(fb.node(frameMat, name: "frame"))

        // seat post, saddle, stem, handlebars
        let acc = MeshBuilder()
        acc.addCylinder(from: V3(0, 0.92, 0.41), to: V3(0, 1.03, 0.43), r1: 0.014, sides: 8)
        acc.addCylinder(from: headTop, to: V3(0, 1.21, -0.40), r1: 0.018, sides: 8)
        rig.root.addChildNode(acc.node(chrome))

        let sad = MeshBuilder()
        sad.addEllipsoid(center: V3(0, 1.05, 0.44), radii: V3(0.09, 0.035, 0.17), segments: 14, rings: 8)
        sad.addEllipsoid(center: V3(0, 1.06, 0.34), radii: V3(0.05, 0.03, 0.08), segments: 10, rings: 6)
        rig.root.addChildNode(sad.node(leather))

        var halfBar: [V3]
        switch barKind {
        case 0:
            halfBar = [V3(-0.29, 1.17, -0.50), V3(-0.31, 1.20, -0.40), V3(-0.20, 1.22, -0.36), V3(0, 1.22, -0.36)]
            rig.gripL = V3(-0.29, 1.17, -0.50); rig.gripR = V3(0.29, 1.17, -0.50)
        case 1:
            halfBar = [V3(-0.20, 1.08, -0.55), V3(-0.20, 1.15, -0.58), V3(-0.20, 1.20, -0.50), V3(-0.18, 1.21, -0.42), V3(0, 1.21, -0.42)]
            rig.gripL = V3(-0.20, 1.09, -0.55); rig.gripR = V3(0.20, 1.09, -0.55)
        default:
            halfBar = [V3(-0.34, 1.20, -0.48), V3(-0.30, 1.21, -0.42), V3(0, 1.22, -0.42)]
            rig.gripL = V3(-0.33, 1.20, -0.48); rig.gripR = V3(0.33, 1.20, -0.48)
        }
        let (bpts, brad) = MeshBuilder.spline(mirrorPath(halfBar), [0.014], samples: 4)
        let bars = MeshBuilder()
        bars.addTube(bpts, radii: brad, sides: 8)
        rig.root.addChildNode(bars.node(chrome))
        let grips = MeshBuilder()
        for s: Float in [-1, 1] {
            let g = s < 0 ? rig.gripL : rig.gripR
            grips.addEllipsoid(center: g, radii: V3(0.03, 0.022, 0.05), segments: 8, rings: 5)
        }
        rig.root.addChildNode(grips.node(black))

        // MARK: wheels
        rig.rearWheel.simdPosition = rearAxle
        rig.rearWheel.addChildNode(wheel(radius: R, tire: tireR, spokes: 24, tireMat: tireMat, rimMat: chrome))
        rig.frontWheel.simdPosition = frontAxle
        rig.frontWheel.addChildNode(wheel(radius: R, tire: tireR, spokes: 24, tireMat: tireMat, rimMat: chrome))
        rig.root.addChildNode(rig.rearWheel)
        rig.root.addChildNode(rig.frontWheel)

        // MARK: drivetrain
        let ringG = SCNCylinder(radius: 0.10, height: 0.012)
        ringG.firstMaterial = chrome
        let ring = SCNNode(geometry: ringG)
        ring.simdEulerAngles = V3(0, 0, Float.pi / 2)
        rig.chainring.simdPosition = V3(0.09, bb.y, bb.z)
        rig.chainring.addChildNode(ring)
        rig.root.addChildNode(rig.chainring)

        let chain = MeshBuilder()
        chain.addTube([V3(0.09, bb.y + 0.10, bb.z), V3(0.09, rearAxle.y + 0.045, rearAxle.z)], radii: [0.006], sides: 4)
        chain.addTube([V3(0.09, bb.y - 0.10, bb.z), V3(0.09, rearAxle.y - 0.045, rearAxle.z)], radii: [0.006], sides: 4)
        chain.addCylinder(from: V3(0.09, rearAxle.y, rearAxle.z), to: V3(0.10, rearAxle.y, rearAxle.z), r1: 0.045, sides: 12)
        rig.root.addChildNode(chain.node(black))

        let armLen = (0.11 * 0.11 + BikeRig.crankLen * BikeRig.crankLen).squareRoot()
        for arm in [rig.armL, rig.armR] {
            arm.addChildNode(PelicanBuilder.limb(length: armLen, r1: 0.014, r2: 0.012, chrome))
            rig.root.addChildNode(arm)
        }
        let pedalBox = MeshBuilder()
        pedalBox.addBox(center: .zero, size: V3(0.09, 0.02, 0.11))
        for pedal in [rig.pedalL, rig.pedalR] {
            pedal.addChildNode(pedalBox.node(black))
            rig.root.addChildNode(pedal)
        }

        // MARK: accessories
        let bellMat = M.pbr(rgb(0.9, 0.78, 0.35), metal: 1, rough: 0.2)
        let bg = SCNSphere(radius: 0.04)
        bg.firstMaterial = bellMat
        let bn = SCNNode(geometry: bg)
        rig.bell.addChildNode(bn)
        rig.bell.simdPosition = V3(-0.17, 1.255, -0.40)
        rig.root.addChildNode(rig.bell)

        let wicker = M.pbr(rgb(0.62, 0.42, 0.20), rough: 0.9)
        let bk = MeshBuilder()
        for i in 0..<14 {
            let a = 2 * Float.pi * Float(i) / 14
            bk.addTube([V3(cos(a) * 0.16, 0, sin(a) * 0.16), V3(cos(a) * 0.21, 0.17, sin(a) * 0.21)], radii: [0.005], sides: 4, caps: false)
        }
        for k in 0..<3 {
            let y = Float(k) * 0.085
            let rr = lerpF(0.16, 0.21, Float(k) / 2)
            var ringPts: [V3] = []
            for i in 0...20 {
                let a = 2 * Float.pi * Float(i) / 20
                ringPts.append(V3(cos(a) * rr, y, sin(a) * rr))
            }
            bk.addTube(ringPts, radii: [0.006], sides: 4, caps: false)
        }
        bk.addCylinder(from: V3(0, 0, 0), to: V3(0, 0.008, 0), r1: 0.16, sides: 16)
        rig.basket.addChildNode(bk.node(wicker))
        rig.basket.simdPosition = V3(0, 1.0, -0.84)
        rig.root.addChildNode(rig.basket)

        let tl = MeshBuilder()
        tl.addBox(center: .zero, size: V3(0.05, 0.07, 0.03))
        rig.tailLight.addChildNode(tl.node(M.glow(rgb(1, 0.1, 0.1), intensity: 2.2)))
        let lightNode = SCNNode()
        let l = SCNLight()
        l.type = .omni
        l.color = rgb(1, 0.1, 0.1)
        l.intensity = 120
        l.attenuationEndDistance = 2.5
        lightNode.light = l
        lightNode.simdPosition = V3(0, 0, 0.1)
        rig.tailLight.addChildNode(lightNode)
        rig.tailLight.simdPosition = V3(0, 0.95, 0.52)
        rig.root.addChildNode(rig.tailLight)

        return rig
    }
}
