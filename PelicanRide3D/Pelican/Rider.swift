import SceneKit
import AppKit
import simd

/// Pelican + bicycle. Pedalling drives crank, wheels, and a two-bone leg IK; wings flap with speed.
final class Rider {
    let root = SCNNode()
    let rig: PelicanRig
    private(set) var bike: BikeRig
    private(set) var outfit = Outfit()
    private var currentStyleID = ""
    private var frameMat: SCNMaterial
    private var crank: Float = 0
    private var wheelAngle: Float = 0
    private var wingBaseL = idQuat
    private var wingBaseR = idQuat
    private var wingLen: Float = 0.82

    init() {
        rig = PelicanBuilder.build()
        frameMat = BikeBuilder.frameMaterial(color: rgb(0.85, 0.10, 0.12))
        bike = BikeBuilder.build(style: Catalog.shared.bikeStyle("retro"), frameMat: frameMat)
        currentStyleID = "retro"
        root.addChildNode(rig.root)
        root.addChildNode(bike.root)
        computeWingPose()
        apply(Outfit(), force: true)
    }

    // MARK: outfit

    func apply(_ o: Outfit, force: Bool = false) {
        let old = outfit
        outfit = o
        let cat = Catalog.shared

        if force || o.hat != old.hat { replace(rig.headMount, with: cat.hat(o.hat).map { Wardrobe.hat($0) }) }
        if force || o.clothes != old.clothes { replace(rig.torsoMount, with: cat.clothes(o.clothes).map { Wardrobe.clothes($0) }) }
        if force || o.shoes != old.shoes {
            let part = cat.shoes(o.shoes)
            replace(rig.shoeMountL, with: part.map { Wardrobe.shoe($0) })
            replace(rig.shoeMountR, with: part.map { Wardrobe.shoe($0) })
        }
        if force || o.bikeStyle != old.bikeStyle { rebuildBike(styleID: o.bikeStyle) }

        let color: NSColor
        if o.bikeColor == "custom", let c = o.customColor {
            color = NSColor(rgbArray: c)
        } else {
            color = cat.bikeColor(o.bikeColor)?.uiColor ?? rgb(0.85, 0.1, 0.12)
        }
        frameMat.diffuse.contents = color

        bike.bell.isHidden = !o.bell
        bike.basket.isHidden = !o.basket
        bike.tailLight.isHidden = !o.tailLight
    }

    private func replace(_ mount: SCNNode, with node: SCNNode?) {
        mount.childNodes.forEach { $0.removeFromParentNode() }
        if let n = node { mount.addChildNode(n) }
    }

    private func rebuildBike(styleID: String) {
        if styleID == currentStyleID && bike.root.parent != nil { return }
        bike.root.removeFromParentNode()
        bike = BikeBuilder.build(style: Catalog.shared.bikeStyle(styleID), frameMat: frameMat)
        currentStyleID = styleID
        root.addChildNode(bike.root)
        computeWingPose()
        bike.bell.isHidden = !outfit.bell
        bike.basket.isHidden = !outfit.basket
        bike.tailLight.isHidden = !outfit.tailLight
    }

    /// Aims each wing from its shoulder to the handlebar grip of the current bike style.
    private func computeWingPose() {
        let lean = quatX(PelicanRig.torsoLean)
        let torsoPos = PelicanRig.torsoBase
        func pose(shoulder: V3, grip: V3) -> (simd_quatf, Float) {
            let shoulderWorld = torsoPos + lean.act(shoulder)
            let dirWorld = grip - shoulderWorld
            let dirLocal = lean.inverse.act(dirWorld)
            let len = simd_length(dirLocal)
            let q = simd_quatf(from: V3(0, 0, -1), to: dirLocal / max(len, 1e-4))
            return (q, len)
        }
        let l = pose(shoulder: PelicanRig.shoulderL, grip: bike.gripL)
        let r = pose(shoulder: PelicanRig.shoulderR, grip: bike.gripR)
        wingBaseL = l.0
        wingBaseR = r.0
        wingLen = (l.1 + r.1) / 2
        rig.wingL.simdScale = V3(1, 1, wingLen / 0.82)
        rig.wingR.simdScale = V3(1, 1, wingLen / 0.82)
        rig.wingL.simdOrientation = wingBaseL
        rig.wingR.simdOrientation = wingBaseR
    }

    // MARK: per-frame

    func update(dt: Float, time: Float, speed: Float) {
        let R = bike.wheelRadius
        wheelAngle += speed / R * dt
        crank += speed * 0.62 * dt

        bike.rearWheel.simdEulerAngles = V3(-wheelAngle, 0, 0)
        bike.frontWheel.simdEulerAngles = V3(-wheelAngle, 0.04 * sin(time * 0.6), 0)
        bike.chainring.simdEulerAngles = V3(-crank, 0, 0)

        let bb = BikeRig.bb
        func pedal(side: Float, phase: Float) -> V3 {
            let a = -(crank + phase)
            return V3(side * 0.20, bb.y + BikeRig.crankLen * sin(a), bb.z - BikeRig.crankLen * cos(a))
        }
        let pL = pedal(side: -1, phase: Float.pi)
        let pR = pedal(side: 1, phase: 0)
        bike.pedalL.simdPosition = pL
        bike.pedalR.simdPosition = pR
        orient(bike.armL, V3(-0.09, bb.y, bb.z), pL + V3(0.07, 0, 0))
        orient(bike.armR, V3(0.09, bb.y, bb.z), pR - V3(0.07, 0, 0))

        let bob = 0.012 * sin(crank * 2)
        rig.torso.simdPosition = PelicanRig.torsoBase + V3(0, bob, 0)
        rig.head.simdEulerAngles = V3(-PelicanRig.torsoLean + 0.03 * sin(crank * 2 + 1), 0.05 * sin(time * 0.8), 0)
        rig.tail.simdEulerAngles = V3(0, 0.18 * sin(time * 2.2), 0)

        let amp = 0.035 + 0.012 * speed
        let fl = amp * sin(time * 5.5)
        rig.wingL.simdOrientation = wingBaseL * quatZ(fl)
        rig.wingR.simdOrientation = wingBaseR * quatZ(-fl * 0.9)

        solveLeg(hip: PelicanRig.hipL, ankle: pL + V3(0, 0.07, 0.05), thigh: rig.thighL, shin: rig.shinL, foot: rig.footL, tilt: sin(crank) * 0.15)
        solveLeg(hip: PelicanRig.hipR, ankle: pR + V3(0, 0.07, 0.05), thigh: rig.thighR, shin: rig.shinR, foot: rig.footR, tilt: sin(crank + Float.pi) * 0.15)

        root.simdEulerAngles = V3(0, 0, 0.018 * sin(time * 0.7))
    }

    private func orient(_ n: SCNNode, _ a: V3, _ b: V3) {
        let v = b - a
        let l = simd_length(v)
        if l < 1e-5 { return }
        n.simdPosition = a
        n.simdOrientation = simd_quatf(from: V3(0, 1, 0), to: v / l)
    }

    private func solveLeg(hip: V3, ankle: V3, thigh: SCNNode, shin: SCNNode, foot: SCNNode, tilt: Float) {
        let l1 = PelicanRig.thighLen, l2 = PelicanRig.shinLen
        let d = ankle - hip
        let full = simd_length(d)
        if full < 0.001 { return }
        let dir = d / full
        let dist = min(max(full, 0.2), l1 + l2 - 0.003)
        let a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
        let h = max(l1 * l1 - a * a, 0).squareRoot()
        let pole = simd_normalize(V3(0, 0.35, -1))
        let perp = simd_normalize(pole - dir * simd_dot(pole, dir))
        let knee = hip + dir * a + perp * h
        let end = hip + dir * dist
        orient(thigh, hip, knee)
        orient(shin, knee, end)
        foot.simdPosition = end
        foot.simdEulerAngles = V3(tilt, 0, 0)
    }
}
