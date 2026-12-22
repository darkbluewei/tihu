import SceneKit
import simd

/// Orbit camera around the rider. Both modes feed the same smoothed target values, so switching
/// between 自动巡游 and 自由观察 never makes the camera jump.
final class CameraRig {
    var yaw: Float = 0.15
    var pitch: Float = 0.2
    var dist: Float = 5.2
    var fov: Float = 52
    var tYaw: Float = 0.15
    var tPitch: Float = 0.2
    var tDist: Float = 5.2
    var tFov: Float = 52
    let target = V3(0, 1.25, 0.1)

    private var tourTime: Float = 0

    struct Shot { let yaw: Float; let pitch: Float; let dist: Float; let fov: Float }
    private let shots: [Shot] = [
        Shot(yaw: 0.15, pitch: 0.18, dist: 5.0, fov: 52),     // chase
        Shot(yaw: 0.95, pitch: 0.34, dist: 5.8, fov: 50),     // rear-left, high
        Shot(yaw: 1.57, pitch: 0.12, dist: 4.6, fov: 46),     // side profile
        Shot(yaw: 2.95, pitch: 0.08, dist: 4.2, fov: 58),     // heroic front, low
        Shot(yaw: -2.4, pitch: 0.30, dist: 5.2, fov: 50),     // front-right
        Shot(yaw: -0.35, pitch: 0.90, dist: 7.0, fov: 55)     // high chase
    ]
    private let shotLength: Float = 11

    func drag(dx: Float, dy: Float) {
        tYaw -= dx * 0.006
        tPitch = clampf(tPitch + dy * 0.005, 0.02, 1.35)
    }

    func zoom(_ amount: Float) {
        tDist = clampf(tDist * exp(-amount), 2.0, 16)
    }

    private func angleDelta(_ a: Float, _ b: Float) -> Float {
        var d = b - a
        while d > Float.pi { d -= 2 * Float.pi }
        while d < -Float.pi { d += 2 * Float.pi }
        return d
    }

    func update(dt: Float, mode: CameraMode) {
        if mode == .tour {
            tourTime += dt
            let total = shotLength * Float(shots.count)
            let t = tourTime.truncatingRemainder(dividingBy: total)
            let idx = Int(t / shotLength)
            let u = (t - Float(idx) * shotLength) / shotLength
            let a = shots[idx % shots.count]
            let b = shots[(idx + 1) % shots.count]
            let k = smoothf(0.62, 1.0, u)
            let ya = a.yaw + angleDelta(a.yaw, b.yaw) * k
            tYaw = ya + 0.08 * sin(tourTime * 0.5)
            tPitch = lerpF(a.pitch, b.pitch, k)
            tDist = lerpF(a.dist, b.dist, k) + 0.25 * sin(tourTime * 0.4)
            tFov = lerpF(a.fov, b.fov, k)
        }
        let s = 1 - exp(-dt * 3.5)
        yaw += angleDelta(yaw, tYaw) * s
        pitch += (tPitch - pitch) * s
        dist += (tDist - dist) * s
        fov += (tFov - fov) * s
    }

    func apply(to node: SCNNode) {
        let cp = cos(pitch)
        let pos = target + V3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp) * dist
        node.simdPosition = pos
        node.simdLook(at: target)
        node.camera?.fieldOfView = CGFloat(fov)
    }
}
