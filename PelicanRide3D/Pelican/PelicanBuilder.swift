import SceneKit
import AppKit
import simd

/// Node hierarchy of the pelican. Mount nodes are the attachment points for wardrobe items.
final class PelicanRig {
    let root = SCNNode()
    let torso = SCNNode()
    let head = SCNNode()
    let wingL = SCNNode()
    let wingR = SCNNode()
    let tail = SCNNode()
    let thighL = SCNNode()
    let shinL = SCNNode()
    let thighR = SCNNode()
    let shinR = SCNNode()
    let footL = SCNNode()
    let footR = SCNNode()
    let headMount = SCNNode()
    let torsoMount = SCNNode()
    let shoeMountL = SCNNode()
    let shoeMountR = SCNNode()

    static let torsoBase = V3(0, 1.38, 0.28)
    static let torsoLean: Float = -0.35
    static let hipL = V3(-0.12, 1.07, 0.40)
    static let hipR = V3(0.12, 1.07, 0.40)
    static let shoulderL = V3(-0.30, 0.18, 0.0)
    static let shoulderR = V3(0.30, 0.18, 0.0)
    static let thighLen: Float = 0.44
    static let shinLen: Float = 0.46
}

enum PelicanBuilder {
    /// A limb is a tube along +Y whose origin is the joint, so it can be re-aimed every frame.
    static func limb(length: Float, r1: Float, r2: Float, _ m: SCNMaterial) -> SCNNode {
        let b = MeshBuilder()
        b.addTube([V3(0, 0, 0), V3(0, length, 0)], radii: [r1, r2], sides: 10)
        return b.node(m)
    }

    static func build() -> PelicanRig {
        let rig = PelicanRig()
        let feather = M.feather()
        let dark = M.pbr(rgb(0.17, 0.17, 0.21), rough: 0.8)
        let beakMat = M.pbr(rgb(1.0, 0.70, 0.18), rough: 0.35)
        let pouchMat = M.pbr(rgb(0.97, 0.74, 0.52), rough: 0.5)
        pouchMat.isDoubleSided = true
        let legMat = M.pbr(rgb(0.95, 0.50, 0.15), rough: 0.55)
        let eyeMat = M.pbr(rgb(0.02, 0.02, 0.03), metal: 0.2, rough: 0.05)
        let eyeShine = M.glow(rgb(1, 1, 1), intensity: 1.2)

        // MARK: torso + neck
        rig.torso.simdPosition = PelicanRig.torsoBase
        rig.torso.simdEulerAngles = V3(PelicanRig.torsoLean, 0, 0)
        rig.root.addChildNode(rig.torso)

        let body = MeshBuilder()
        body.addEllipsoid(center: V3(0, 0, 0), radii: V3(0.30, 0.42, 0.36), segments: 28, rings: 18)
        body.addEllipsoid(center: V3(0, 0.06, -0.13), radii: V3(0.26, 0.33, 0.27), segments: 24, rings: 14)
        let (np, nr) = MeshBuilder.spline(
            [V3(0, 0.28, -0.04), V3(0, 0.46, -0.06), V3(0, 0.64, 0.04), V3(0, 0.80, 0.03), V3(0, 0.93, -0.12)],
            [0.12, 0.085, 0.07, 0.065, 0.06], samples: 5)
        body.addTube(np, radii: nr, sides: 14, flatten: 1, ref: V3(1, 0, 0), caps: false)
        rig.torso.addChildNode(body.node(feather, name: "body"))
        rig.torsoMount.name = "torsoMount"
        rig.torso.addChildNode(rig.torsoMount)

        // tail
        rig.tail.simdPosition = V3(0, -0.28, 0.30)
        let tb = MeshBuilder()
        tb.addEllipsoid(center: V3(0, 0, 0.10), radii: V3(0.11, 0.03, 0.22), rotation: quatX(0.3), segments: 16, rings: 8)
        rig.tail.addChildNode(tb.node(dark))
        rig.torso.addChildNode(rig.tail)

        // MARK: head, bill, pouch
        rig.head.simdPosition = V3(0, 0.93, -0.12)
        rig.head.simdEulerAngles = V3(-PelicanRig.torsoLean, 0, 0)
        rig.torso.addChildNode(rig.head)

        let hb = MeshBuilder()
        hb.addEllipsoid(center: V3(0, 0, 0), radii: V3(0.105, 0.10, 0.15), segments: 22, rings: 14)
        hb.addEllipsoid(center: V3(0, 0.02, 0.10), radii: V3(0.07, 0.06, 0.09), segments: 14, rings: 8)
        rig.head.addChildNode(hb.node(feather))

        let (bp, br) = MeshBuilder.spline(
            [V3(0, -0.005, -0.09), V3(0, -0.012, -0.32), V3(0, -0.03, -0.58), V3(0, -0.07, -0.74)],
            [0.052, 0.046, 0.034, 0.012], samples: 5)
        let beak = MeshBuilder()
        beak.addTube(bp, radii: br, sides: 12, flatten: 0.5, ref: V3(1, 0, 0))
        rig.head.addChildNode(beak.node(beakMat, name: "beak"))

        let (pp, pr) = MeshBuilder.spline(
            [V3(0, -0.055, -0.12), V3(0, -0.115, -0.34), V3(0, -0.10, -0.56), V3(0, -0.05, -0.72)],
            [0.045, 0.07, 0.05, 0.012], samples: 5)
        let pouch = MeshBuilder()
        pouch.addTube(pp, radii: pr, sides: 12, flatten: 0.9, ref: V3(1, 0, 0))
        rig.head.addChildNode(pouch.node(pouchMat, name: "pouch"))

        let eyes = MeshBuilder()
        let shine = MeshBuilder()
        for s: Float in [-1, 1] {
            eyes.addEllipsoid(center: V3(s * 0.088, 0.03, -0.07), radii: V3(0.022, 0.022, 0.022), segments: 10, rings: 6)
            shine.addEllipsoid(center: V3(s * 0.098, 0.04, -0.082), radii: V3(0.006, 0.006, 0.006), segments: 6, rings: 4)
        }
        rig.head.addChildNode(eyes.node(eyeMat))
        rig.head.addChildNode(shine.node(eyeShine))

        rig.headMount.simdPosition = V3(0, 0.095, 0.01)
        rig.headMount.name = "headMount"
        rig.head.addChildNode(rig.headMount)

        // MARK: wings
        rig.wingL.simdPosition = PelicanRig.shoulderL
        rig.wingR.simdPosition = PelicanRig.shoulderR
        rig.wingL.addChildNode(wing(side: -1, feather: feather, dark: dark))
        rig.wingR.addChildNode(wing(side: 1, feather: feather, dark: dark))
        rig.torso.addChildNode(rig.wingL)
        rig.torso.addChildNode(rig.wingR)

        // MARK: legs and webbed feet
        rig.root.addChildNode(rig.thighL)
        rig.root.addChildNode(rig.thighR)
        rig.root.addChildNode(rig.shinL)
        rig.root.addChildNode(rig.shinR)
        for (thigh, shin) in [(rig.thighL, rig.shinL), (rig.thighR, rig.shinR)] {
            thigh.addChildNode(limb(length: PelicanRig.thighLen, r1: 0.06, r2: 0.04, feather))
            shin.addChildNode(limb(length: PelicanRig.shinLen, r1: 0.024, r2: 0.019, legMat))
        }
        for (foot, mount) in [(rig.footL, rig.shoeMountL), (rig.footR, rig.shoeMountR)] {
            let fb = MeshBuilder()
            fb.addEllipsoid(center: V3(0, -0.02, -0.08), radii: V3(0.06, 0.014, 0.11), segments: 14, rings: 6)
            for k in -1...1 {
                fb.addTube([V3(0, -0.02, -0.02), V3(Float(k) * 0.07, -0.02, -0.21)], radii: [0.014, 0.01], sides: 6)
            }
            foot.addChildNode(fb.node(legMat))
            foot.addChildNode(mount)
            rig.root.addChildNode(foot)
        }
        return rig
    }

    /// Wing hangs along local -Z from the shoulder; feathers fan out sideways.
    static func wing(side: Float, feather: SCNMaterial, dark: SCNMaterial) -> SCNNode {
        let n = SCNNode()
        let arm = MeshBuilder()
        arm.addTube([V3(0, 0, 0), V3(0, -0.01, -0.4), V3(0, -0.02, -0.82)], radii: [0.075, 0.06, 0.04],
                    sides: 10, flatten: 0.55, ref: V3(1, 0, 0))
        let fl = MeshBuilder()
        let tips = MeshBuilder()
        let sweep = quatY(-side * 0.18)
        for i in 0..<7 {
            let z = -0.12 - Float(i) * 0.11
            let len: Float = 0.34 - Float(i) * 0.02
            fl.addBox(center: V3(side * (0.06 + len / 2), 0, z), size: V3(len, 0.012, 0.085), rotation: sweep)
            tips.addBox(center: V3(side * (0.06 + len + 0.02), 0, z + side * side * 0.02), size: V3(0.07, 0.012, 0.085), rotation: sweep)
        }
        n.addChildNode(arm.node(feather))
        n.addChildNode(fl.node(feather))
        n.addChildNode(tips.node(dark))
        return n
    }
}
