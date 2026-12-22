import SceneKit
import simd

typealias V3 = SIMD3<Float>
typealias V2 = SIMD2<Float>

let idQuat = simd_quatf(angle: 0, axis: V3(0, 1, 0))

@inline(__always) func lerpF(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
@inline(__always) func lerp3(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
@inline(__always) func clampf(_ x: Float, _ lo: Float, _ hi: Float) -> Float { min(max(x, lo), hi) }
func smoothf(_ a: Float, _ b: Float, _ x: Float) -> Float {
    let t = clampf((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
}
func sv(_ v: V3) -> SCNVector3 { SCNVector3(x: CGFloat(v.x), y: CGFloat(v.y), z: CGFloat(v.z)) }
func quatY(_ a: Float) -> simd_quatf { simd_quatf(angle: a, axis: V3(0, 1, 0)) }
func quatX(_ a: Float) -> simd_quatf { simd_quatf(angle: a, axis: V3(1, 0, 0)) }
func quatZ(_ a: Float) -> simd_quatf { simd_quatf(angle: a, axis: V3(0, 0, 1)) }

/// Small deterministic random generator so every launch builds the same world.
struct RNG {
    var state: UInt64
    init(_ seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float((state >> 40) & 0xFFFFFF) / Float(0x1000000)
    }
    mutating func range(_ a: Float, _ b: Float) -> Float { a + (b - a) * next() }
}

/// Accumulates triangles (positions, normals, uvs) and produces one SCNGeometry.
final class MeshBuilder {
    private(set) var pos: [V3] = []
    private(set) var nrm: [V3] = []
    private(set) var uvs: [V2] = []
    private(set) var idx: [UInt32] = []

    var isEmpty: Bool { idx.isEmpty }
    private var base: UInt32 { UInt32(pos.count) }

    private func push(_ p: V3, _ n: V3, _ uv: V2) {
        pos.append(p); nrm.append(n); uvs.append(uv)
    }

    static func perp(_ t: V3, _ ref: V3) -> V3 {
        var u = ref - t * simd_dot(ref, t)
        if simd_length(u) < 1e-4 {
            let alt: V3 = abs(t.x) < 0.9 ? V3(1, 0, 0) : V3(0, 1, 0)
            u = alt - t * simd_dot(alt, t)
        }
        return simd_normalize(u)
    }

    // MARK: primitives

    func addQuadN(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ n: V3, _ uvScale: V2) {
        let i = base
        push(a, n, V2(0, 0))
        push(b, n, V2(uvScale.x, 0))
        push(c, n, V2(uvScale.x, uvScale.y))
        push(d, n, V2(0, uvScale.y))
        idx += [i, i + 1, i + 2, i, i + 2, i + 3]
    }

    func addQuad(_ a: V3, _ b: V3, _ c: V3, _ d: V3, uvScale: V2 = V2(1, 1)) {
        let n = simd_cross(b - a, d - a)
        let l = simd_length(n)
        if l < 1e-9 { return }
        addQuadN(a, b, c, d, n / l, uvScale)
    }

    func addTriangle(_ a: V3, _ b: V3, _ c: V3) {
        let n = simd_cross(b - a, c - a)
        let l = simd_length(n)
        if l < 1e-9 { return }
        let nn = n / l
        let i = base
        push(a, nn, V2(0, 0))
        push(b, nn, V2(1, 0))
        push(c, nn, V2(0.5, 1))
        idx += [i, i + 1, i + 2]
    }

    func addBox(center: V3, size: V3, rotation: simd_quatf = idQuat) {
        let X = rotation.act(V3(size.x / 2, 0, 0))
        let Y = rotation.act(V3(0, size.y / 2, 0))
        let Z = rotation.act(V3(0, 0, size.z / 2))
        let faces: [(V3, V3, V3)] = [(X, Y, Z), (-X, Z, Y), (Y, Z, X), (-Y, X, Z), (Z, X, Y), (-Z, Y, X)]
        for (n, u, v) in faces {
            let c0 = center + n
            let nn = simd_normalize(n)
            addQuadN(c0 - u - v, c0 + u - v, c0 + u + v, c0 - u + v, nn, V2(1, 1))
        }
    }

    func addEllipsoid(center: V3, radii: V3, rotation: simd_quatf = idQuat, segments: Int = 20, rings: Int = 12,
                      lat: ClosedRange<Float> = 0...1, bump: ((V3) -> Float)? = nil) {
        let b0 = base
        for r in 0...rings {
            let f = Float(r) / Float(rings)
            let phi = Float.pi * (lat.lowerBound + (lat.upperBound - lat.lowerBound) * f)
            for s in 0...segments {
                let th = 2 * Float.pi * Float(s) / Float(segments)
                let d = V3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
                var k: Float = 1
                if let bf = bump { k += bf(d) }
                let local = V3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * k
                let p = center + rotation.act(local)
                let nl = V3(d.x / radii.x, d.y / radii.y, d.z / radii.z)
                let n = simd_normalize(rotation.act(nl))
                push(p, n, V2(Float(s) / Float(segments), f))
            }
        }
        let stride = UInt32(segments + 1)
        for r in 0..<rings {
            for s in 0..<segments {
                let a = b0 + UInt32(r) * stride + UInt32(s)
                let b = a + stride
                idx += [a, a + 1, b, a + 1, b + 1, b]
            }
        }
    }

    private func addFan(center: V3, ring: [V3], normal: V3, reversed: Bool) {
        let c = base
        push(center, normal, V2(0.5, 0.5))
        for p in ring { push(p, normal, V2(0.5, 0.5)) }
        let n = ring.count
        if n < 2 { return }
        for i in 0..<(n - 1) {
            let a = c + 1 + UInt32(i)
            let b = a + 1
            if reversed { idx += [c, b, a] } else { idx += [c, a, b] }
        }
    }

    /// Swept tube. `flatten` squashes the second axis (v) so beaks, wings and leaves can be flat.
    func addTube(_ path: [V3], radii: [Float], sides: Int = 10, flatten: Float = 1,
                 ref: V3 = V3(0, 1, 0), caps: Bool = true) {
        let n = path.count
        guard n >= 2, !radii.isEmpty else { return }
        var tans: [V3] = []
        for i in 0..<n {
            let a = path[max(i - 1, 0)]
            let b = path[min(i + 1, n - 1)]
            let d = b - a
            tans.append(simd_length(d) < 1e-7 ? V3(0, 1, 0) : simd_normalize(d))
        }
        var u = MeshBuilder.perp(tans[0], ref)
        let b0 = base
        var startRing: [V3] = []
        var endRing: [V3] = []
        for i in 0..<n {
            u = MeshBuilder.perp(tans[i], u)
            let v = simd_cross(tans[i], u)
            let r = max(radii[min(i, radii.count - 1)], 1e-4)
            let rv = r * flatten
            for s in 0...sides {
                let a = Float(s) / Float(sides) * 2 * Float.pi
                let ca = cos(a), sa = sin(a)
                let p = path[i] + u * (ca * r) + v * (sa * rv)
                let nn = simd_normalize(u * (ca / r) + v * (sa / rv))
                push(p, nn, V2(Float(s) / Float(sides), Float(i) / Float(n - 1)))
                if i == 0 { startRing.append(p) }
                if i == n - 1 { endRing.append(p) }
            }
        }
        let stride = UInt32(sides + 1)
        for i in 0..<(n - 1) {
            for s in 0..<sides {
                let a = b0 + UInt32(i) * stride + UInt32(s)
                let b = a + stride
                idx += [a, a + 1, b, a + 1, b + 1, b]
            }
        }
        if caps {
            addFan(center: path[0], ring: startRing, normal: -tans[0], reversed: true)
            addFan(center: path[n - 1], ring: endRing, normal: tans[n - 1], reversed: false)
        }
    }

    func addCylinder(from a: V3, to b: V3, r1: Float, r2: Float? = nil, sides: Int = 12, caps: Bool = true) {
        addTube([a, b], radii: [r1, r2 ?? r1], sides: sides, caps: caps)
    }

    /// Gable roof with ridge along Z. `center` is the middle of the eave line.
    func addGableRoof(center: V3, width: Float, depth: Float, height: Float, overhang: Float, tile: Float = 0.8) {
        let hw = width / 2 + overhang
        let hd = depth / 2 + overhang
        let c = center
        let slope = (V2(hw, height)).length
        let uvS = V2(depth / tile, slope / tile)
        addQuad(c + V3(-hw, 0, -hd), c + V3(-hw, 0, hd), c + V3(0, height, hd), c + V3(0, height, -hd), uvScale: uvS)
        addQuad(c + V3(hw, 0, hd), c + V3(hw, 0, -hd), c + V3(0, height, -hd), c + V3(0, height, hd), uvScale: uvS)
        let w2 = width / 2
        addTriangle(c + V3(-w2, 0, depth / 2), c + V3(w2, 0, depth / 2), c + V3(0, height * 0.995, depth / 2))
        addTriangle(c + V3(w2, 0, -depth / 2), c + V3(-w2, 0, -depth / 2), c + V3(0, height * 0.995, -depth / 2))
    }

    // MARK: splines

    static func spline(_ pts: [V3], _ radii: [Float], samples: Int = 6) -> ([V3], [Float]) {
        let n = pts.count
        if n < 3 { return (pts, radii) }
        var out: [V3] = []
        var rr: [Float] = []
        for i in 0..<(n - 1) {
            let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, n - 1)]
            let r1 = radii[min(i, radii.count - 1)]
            let r2 = radii[min(i + 1, radii.count - 1)]
            for k in 0..<samples {
                let t = Float(k) / Float(samples)
                let t2 = t * t
                let t3 = t2 * t
                let a: V3 = p1 * 2
                let b: V3 = (p2 - p0) * t
                var cc: V3 = p0 * 2
                cc = cc - p1 * 5
                cc = cc + p2 * 4
                cc = cc - p3
                let c: V3 = cc * t2
                var dd: V3 = p1 * 3
                dd = dd - p0
                dd = dd - p2 * 3
                dd = dd + p3
                let d: V3 = dd * t3
                let sum: V3 = a + b + c + d
                out.append(sum * 0.5)
                rr.append(lerpF(r1, r2, t))
            }
        }
        out.append(pts[n - 1])
        rr.append(radii[min(n - 1, radii.count - 1)])
        return (out, rr)
    }

    // MARK: output

    func build() -> SCNGeometry {
        let vData = pos.withUnsafeBufferPointer { Data(buffer: $0) }
        let nData = nrm.withUnsafeBufferPointer { Data(buffer: $0) }
        let tData = uvs.withUnsafeBufferPointer { Data(buffer: $0) }
        let iData = idx.withUnsafeBufferPointer { Data(buffer: $0) }
        let vs = SCNGeometrySource(data: vData, semantic: .vertex, vectorCount: pos.count,
                                   usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
                                   dataOffset: 0, dataStride: MemoryLayout<V3>.stride)
        let ns = SCNGeometrySource(data: nData, semantic: .normal, vectorCount: nrm.count,
                                   usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
                                   dataOffset: 0, dataStride: MemoryLayout<V3>.stride)
        let ts = SCNGeometrySource(data: tData, semantic: .texcoord, vectorCount: uvs.count,
                                   usesFloatComponents: true, componentsPerVector: 2, bytesPerComponent: 4,
                                   dataOffset: 0, dataStride: MemoryLayout<V2>.stride)
        let el = SCNGeometryElement(data: iData, primitiveType: .triangles, primitiveCount: idx.count / 3, bytesPerIndex: 4)
        return SCNGeometry(sources: [vs, ns, ts], elements: [el])
    }

    func node(_ m: SCNMaterial, name: String? = nil) -> SCNNode {
        if isEmpty { return SCNNode() }
        let g = build()
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.name = name
        return n
    }
}

extension SIMD2 where Scalar == Float {
    var length: Float { (x * x + y * y).squareRoot() }
}

/// Node helpers shared by builders.
func makeBox(_ size: V3, at p: V3, _ m: SCNMaterial, chamfer: CGFloat = 0) -> SCNNode {
    let g = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: chamfer)
    g.firstMaterial = m
    let n = SCNNode(geometry: g)
    n.simdPosition = p
    return n
}

func makePlane(width: Float, length: Float, at p: V3, _ m: SCNMaterial, segs: (Int, Int) = (1, 1)) -> SCNNode {
    let g = SCNPlane(width: CGFloat(width), height: CGFloat(length))
    g.widthSegmentCount = segs.0
    g.heightSegmentCount = segs.1
    g.firstMaterial = m
    let n = SCNNode(geometry: g)
    n.simdEulerAngles = V3(-Float.pi / 2, 0, 0)
    n.simdPosition = p
    return n
}

/// Vertical sign / screen plane facing +Z (rotate yourself).
func makeScreen(width: Float, height: Float, at p: V3, _ m: SCNMaterial) -> SCNNode {
    let g = SCNPlane(width: CGFloat(width), height: CGFloat(height))
    g.firstMaterial = m
    let n = SCNNode(geometry: g)
    n.simdPosition = p
    return n
}
