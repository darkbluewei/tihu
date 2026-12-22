import SceneKit
import AppKit
import Metal
import simd

/// Renders each wardrobe item offscreen so the panel has live-generated thumbnails (no image assets).
enum ThumbnailProvider {
    static func generateAll(into state: AppState) {
        guard let device = MTLCreateSystemDefaultDevice() else { return }
        let renderer = SCNRenderer(device: device, options: nil)
        let cat = Catalog.shared
        var out: [String: NSImage] = [:]

        func snap(_ key: String, _ node: SCNNode, cam: V3, look: V3) {
            let scene = SCNScene()
            scene.background.contents = rgb(0.20, 0.22, 0.27)
            scene.rootNode.addChildNode(node)
            let amb = SCNNode(); amb.light = SCNLight(); amb.light?.type = .ambient; amb.light?.intensity = 700
            scene.rootNode.addChildNode(amb)
            let sun = SCNNode(); sun.light = SCNLight(); sun.light?.type = .directional; sun.light?.intensity = 1500
            sun.simdPosition = V3(2, 3, 3)
            sun.simdLook(at: V3(0, 0, 0))
            scene.rootNode.addChildNode(sun)
            let cn = SCNNode()
            cn.camera = SCNCamera()
            cn.camera?.fieldOfView = 36
            cn.simdPosition = cam
            cn.simdLook(at: look)
            scene.rootNode.addChildNode(cn)
            renderer.scene = scene
            renderer.pointOfView = cn
            let img = renderer.snapshot(atTime: 0, with: CGSize(width: 192, height: 192), antialiasingMode: .multisampling4X)
            out[key] = img
        }

        let feather = M.pbr(rgb(0.97, 0.95, 0.91), rough: 0.85)
        let legMat = M.pbr(rgb(0.95, 0.50, 0.15), rough: 0.55)

        for p in cat.data.hats {
            let n = SCNNode()
            let head = MeshBuilder()
            head.addEllipsoid(center: V3(0, -0.1, 0), radii: V3(0.105, 0.10, 0.15), segments: 18, rings: 10)
            n.addChildNode(head.node(feather))
            n.addChildNode(Wardrobe.hat(p))
            snap("hat.\(p.id)", n, cam: V3(0.55, 0.35, 0.85), look: V3(0, 0.08, 0))
        }
        for p in cat.data.clothes {
            let n = SCNNode()
            let body = MeshBuilder()
            body.addEllipsoid(center: .zero, radii: V3(0.30, 0.42, 0.36), segments: 22, rings: 14)
            body.addTube([V3(0, 0.28, -0.04), V3(0, 0.55, -0.05), V3(0, 0.78, 0.0)], radii: [0.12, 0.08, 0.065], sides: 12, ref: V3(1, 0, 0))
            n.addChildNode(body.node(feather))
            n.addChildNode(Wardrobe.clothes(p))
            snap("clothes.\(p.id)", n, cam: V3(0.9, 0.5, -2.0), look: V3(0, 0.2, 0))
        }
        for p in cat.data.shoes {
            let n = SCNNode()
            let foot = MeshBuilder()
            foot.addEllipsoid(center: V3(0, -0.02, -0.08), radii: V3(0.06, 0.014, 0.11), segments: 12, rings: 6)
            foot.addTube([V3(0, 0.3, 0.02), V3(0, 0.0, 0.02)], radii: [0.024, 0.02], sides: 8)
            n.addChildNode(foot.node(legMat))
            n.addChildNode(Wardrobe.shoe(p))
            snap("shoes.\(p.id)", n, cam: V3(0.8, 0.15, -0.7), look: V3(0, 0.0, -0.08))
        }
        for p in cat.data.bikeStyles {
            let mat = BikeBuilder.frameMaterial(color: rgb(0.85, 0.10, 0.12))
            let bike = BikeBuilder.build(style: p, frameMat: mat)
            bike.bell.isHidden = false
            snap("style.\(p.id)", bike.root, cam: V3(3.6, 1.1, 1.2), look: V3(0, 0.65, 0))
        }
        state.thumbnails = out
    }
}
