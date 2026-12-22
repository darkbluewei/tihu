import SceneKit
import AppKit
import simd

enum Particles {
    static let soft: NSImage = TexKit.image(TexKit.dot(64))
    static let streak: NSImage = TexKit.image(TexKit.streak(16, 128))
    static let petal: NSImage = TexKit.image(TexKit.ellipse(48, 32))
    static let leaf: NSImage = TexKit.image(TexKit.ellipse(64, 28))
    static let glowImg: NSImage = TexKit.image(TexKit.glow(64))

    static func make(image: NSImage, color: NSColor, size: CGFloat, sizeVar: CGFloat = 0, rate: CGFloat, life: CGFloat,
                     velocity: CGFloat, velVar: CGFloat = 0, dir: V3 = V3(0, -1, 0), spread: CGFloat = 0, box: V3,
                     additive: Bool = false, stretch: CGFloat = 0, accel: V3 = V3(0, 0, 0), spin: CGFloat = 0) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.particleImage = image
        p.particleColor = color
        p.particleSize = size
        p.particleSizeVariation = sizeVar
        p.birthRate = rate
        p.particleLifeSpan = life
        p.particleLifeSpanVariation = life * 0.2
        p.particleVelocity = velocity
        p.particleVelocityVariation = velVar
        p.emitterShape = SCNBox(width: CGFloat(box.x), height: CGFloat(box.y), length: CGFloat(box.z), chamferRadius: 0)
        p.birthLocation = .volume
        p.birthDirection = .constant
        p.emittingDirection = sv(dir)
        p.spreadingAngle = spread
        p.acceleration = sv(accel)
        p.isAffectedByGravity = false
        p.isLightingEnabled = false
        p.blendMode = additive ? .additive : .alpha
        p.loops = true
        p.isLocal = false
        p.stretchFactor = stretch
        p.particleAngularVelocity = spin
        p.warmupDuration = life
        return p
    }

    static func rain() -> SCNParticleSystem {
        make(image: soft, color: rgb(0.75, 0.85, 1.0, 0.55), size: 0.035, rate: 900, life: 0.9, velocity: 17, velVar: 3,
             dir: simd_normalize(V3(0, -1, 0.35)), spread: 2, box: V3(26, 0.2, 26), stretch: 0.14)
    }

    static func snow(rate: CGFloat = 160) -> SCNParticleSystem {
        make(image: soft, color: .white, size: 0.07, sizeVar: 0.04, rate: rate, life: 9, velocity: 1.6, velVar: 0.7,
             dir: simd_normalize(V3(0, -1, 0.7)), spread: 25, box: V3(26, 0.2, 26))
    }

    static func mist(color: NSColor) -> SCNParticleSystem {
        make(image: glowImg, color: color, size: 7, sizeVar: 3, rate: 3, life: 14, velocity: 0.4, velVar: 0.2,
             dir: V3(0.2, 0, 1), spread: 60, box: V3(30, 1, 40), additive: false)
    }

    static func sparks(color: NSColor) -> SCNParticleSystem {
        make(image: soft, color: color, size: 0.08, sizeVar: 0.05, rate: 10, life: 7, velocity: 0.5, velVar: 0.3,
             dir: V3(0, 1, 0.3), spread: 50, box: V3(14, 1, 30), additive: true)
    }

    static func steam() -> SCNParticleSystem {
        make(image: glowImg, color: rgb(0.85, 0.9, 1.0, 0.35), size: 1.4, sizeVar: 0.5, rate: 14, life: 3.2, velocity: 2.4, velVar: 0.6,
             dir: V3(0, 1, 0.1), spread: 14, box: V3(0.3, 0.1, 0.3))
    }

    static func dust(color: NSColor) -> SCNParticleSystem {
        make(image: soft, color: color, size: 0.06, sizeVar: 0.04, rate: 14, life: 8, velocity: 0.3, velVar: 0.2,
             dir: V3(0, 0.1, 1), spread: 120, box: V3(24, 5, 30), additive: true)
    }
}
