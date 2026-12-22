import SceneKit
import AppKit
import simd

/// Generates wearable meshes from `Part` data. Hats are built around the head mount origin,
/// clothes around the torso origin, shoes around the ankle.
enum Wardrobe {
    static func hat(_ p: Part) -> SCNNode {
        let n = SCNNode()
        let main = M.pbr(p.uiColor, rough: 0.7)
        main.isDoubleSided = true
        let accent = M.pbr(p.accentColor, rough: 0.55)
        switch p.shape {
        case "bucket":
            let crownR = p.p("crown", 0.13)
            let brim = p.p("brim", 0.23)
            let b = MeshBuilder()
            b.addCylinder(from: V3(0, -0.03, 0), to: V3(0, 0.12, 0), r1: crownR, r2: crownR * 0.82, sides: 24)
            b.addCylinder(from: V3(0, -0.015, 0), to: V3(0, -0.075, 0), r1: crownR, r2: brim, sides: 28)
            n.addChildNode(b.node(main))
            let band = MeshBuilder()
            band.addCylinder(from: V3(0, 0.0, 0), to: V3(0, 0.03, 0), r1: crownR * 1.01, sides: 24)
            n.addChildNode(band.node(accent))
        case "top":
            let h = p.p("height", 0.30)
            let brim = p.p("brim", 0.20)
            let b = MeshBuilder()
            b.addCylinder(from: V3(0, -0.02, 0), to: V3(0, h, 0), r1: 0.115, sides: 28)
            b.addCylinder(from: V3(0, -0.03, 0), to: V3(0, -0.01, 0), r1: brim, sides: 32)
            n.addChildNode(b.node(main))
            let band = MeshBuilder()
            band.addCylinder(from: V3(0, 0.0, 0), to: V3(0, 0.06, 0), r1: 0.118, sides: 28)
            n.addChildNode(band.node(accent))
        default: // santa
            let h = p.p("height", 0.30)
            let (pts, rad) = MeshBuilder.spline(
                [V3(0, -0.02, 0), V3(0, h * 0.4, 0), V3(0.05, h * 0.8, 0.06), V3(0.14, h * 0.85, 0.16)],
                [0.125, 0.09, 0.05, 0.02], samples: 5)
            let b = MeshBuilder()
            b.addTube(pts, radii: rad, sides: 20)
            n.addChildNode(b.node(main))
            let fur = SCNTorus(ringRadius: 0.125, pipeRadius: 0.032)
            fur.firstMaterial = accent
            let fn = SCNNode(geometry: fur)
            fn.simdPosition = V3(0, -0.01, 0)
            n.addChildNode(fn)
            let pom = SCNSphere(radius: 0.04)
            pom.firstMaterial = accent
            let pn = SCNNode(geometry: pom)
            pn.simdPosition = V3(0.15, h * 0.85 - 0.01, 0.17)
            n.addChildNode(pn)
        }
        n.simdEulerAngles = V3(-0.12, 0, 0)
        return n
    }

    static func clothes(_ p: Part) -> SCNNode {
        let n = SCNNode()
        let main = M.pbr(p.uiColor, rough: 0.8)
        main.isDoubleSided = true
        let accent = M.pbr(p.accentColor, rough: 0.5)
        switch p.shape {
        case "vest":
            let b = MeshBuilder()
            b.addEllipsoid(center: V3(0, 0.0, -0.05), radii: V3(0.335, 0.45, 0.43), segments: 28, rings: 14, lat: 0.27...0.74)
            n.addChildNode(b.node(main))
            let buttons = MeshBuilder()
            for i in 0..<3 {
                buttons.addEllipsoid(center: V3(0, 0.12 - Float(i) * 0.11, -0.47), radii: V3(0.02, 0.02, 0.015), segments: 8, rings: 5)
            }
            n.addChildNode(buttons.node(accent))
        case "scarf":
            let ring = SCNTorus(ringRadius: 0.11, pipeRadius: 0.045)
            ring.firstMaterial = main
            let rn = SCNNode(geometry: ring)
            rn.simdPosition = V3(0, 0.40, -0.05)
            rn.simdEulerAngles = V3(0.15, 0, 0)
            n.addChildNode(rn)
            let tail = MeshBuilder()
            tail.addBox(center: V3(0.07, 0.22, -0.16), size: V3(0.07, 0.34, 0.025), rotation: quatZ(0.12))
            n.addChildNode(tail.node(main))
            let stripes = MeshBuilder()
            for i in 0..<3 {
                let sy: Float = 0.12 + Float(i) * 0.10
                stripes.addBox(center: V3(0.07, sy, -0.168), size: V3(0.072, 0.025, 0.027), rotation: quatZ(0.12))
            }
            n.addChildNode(stripes.node(accent))
        default: // raincoat
            let b = MeshBuilder()
            b.addEllipsoid(center: V3(0, 0.0, -0.05), radii: V3(0.355, 0.47, 0.455), segments: 28, rings: 16, lat: 0.15...0.90)
            b.addEllipsoid(center: V3(0, 0.44, 0.08), radii: V3(0.14, 0.10, 0.12), segments: 14, rings: 8)
            n.addChildNode(b.node(main))
            let zip = MeshBuilder()
            zip.addBox(center: V3(0, 0.0, -0.50), size: V3(0.02, 0.62, 0.012))
            n.addChildNode(zip.node(accent))
        }
        return n
    }

    static func shoe(_ p: Part) -> SCNNode {
        let n = SCNNode()
        let main = M.pbr(p.uiColor, rough: 0.55)
        main.isDoubleSided = true
        let accent = M.pbr(p.accentColor, rough: 0.6)
        switch p.shape {
        case "sneaker":
            let upper = SCNBox(width: 0.13, height: 0.085, length: 0.27, chamferRadius: 0.03)
            upper.firstMaterial = main
            let un = SCNNode(geometry: upper)
            un.simdPosition = V3(0, -0.035, -0.07)
            n.addChildNode(un)
            let sole = MeshBuilder()
            sole.addBox(center: V3(0, -0.09, -0.07), size: V3(0.138, 0.022, 0.285))
            n.addChildNode(sole.node(accent))
            let toe = MeshBuilder()
            toe.addEllipsoid(center: V3(0, -0.04, -0.19), radii: V3(0.06, 0.04, 0.05), segments: 10, rings: 6)
            n.addChildNode(toe.node(main))
        case "boot":
            let b = MeshBuilder()
            b.addCylinder(from: V3(0, 0.16, 0.02), to: V3(0, -0.04, 0.015), r1: 0.052, r2: 0.062, sides: 16)
            b.addBox(center: V3(0, -0.05, -0.08), size: V3(0.12, 0.08, 0.26))
            n.addChildNode(b.node(main))
            let cuff = MeshBuilder()
            cuff.addCylinder(from: V3(0, 0.16, 0.02), to: V3(0, 0.185, 0.02), r1: 0.058, sides: 16)
            cuff.addBox(center: V3(0, -0.095, -0.08), size: V3(0.126, 0.02, 0.27))
            n.addChildNode(cuff.node(accent))
        default: // flipper
            let f = MeshBuilder()
            f.addTube([V3(0, -0.06, -0.02), V3(0, -0.06, -0.36)], radii: [0.045, 0.115], sides: 14, flatten: 0.18, ref: V3(1, 0, 0))
            n.addChildNode(f.node(main))
            let stripe = MeshBuilder()
            stripe.addTube([V3(0, -0.05, -0.20), V3(0, -0.05, -0.30)], radii: [0.08, 0.1], sides: 14, flatten: 0.2, ref: V3(1, 0, 0))
            n.addChildNode(stripe.node(accent))
            let strap = MeshBuilder()
            strap.addCylinder(from: V3(0, 0.0, 0.01), to: V3(0, -0.05, 0.01), r1: 0.05, sides: 12)
            n.addChildNode(strap.node(accent))
        }
        return n
    }
}
