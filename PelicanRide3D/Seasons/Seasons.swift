import SceneKit
import AppKit
import simd

/// Season data. Seasons are fully decoupled from worlds: a world only registers its leaf / grass /
/// snow materials (see `World.foliage`) and the active season recolours them, tints the lights
/// and swaps the falling particles.
extension Season {
    var leafColor: NSColor {
        switch self {
        case .spring: return rgb(0.52, 0.80, 0.36)
        case .summer: return rgb(0.10, 0.42, 0.14)
        case .autumn: return rgb(0.86, 0.42, 0.09)
        case .winter: return rgb(0.35, 0.28, 0.22)
        }
    }
    var grassColor: NSColor {
        switch self {
        case .spring: return rgb(0.40, 0.70, 0.30)
        case .summer: return rgb(0.16, 0.50, 0.18)
        case .autumn: return rgb(0.62, 0.52, 0.24)
        case .winter: return rgb(0.93, 0.95, 0.98)
        }
    }
    var sunTint: NSColor {
        switch self {
        case .spring: return rgb(1.0, 0.97, 0.90)
        case .summer: return rgb(1.0, 0.96, 0.84)
        case .autumn: return rgb(1.0, 0.78, 0.55)
        case .winter: return rgb(0.80, 0.90, 1.0)
        }
    }
    var ambientTint: NSColor {
        switch self {
        case .spring: return rgb(0.85, 0.95, 1.0)
        case .summer: return rgb(0.90, 0.95, 1.0)
        case .autumn: return rgb(1.0, 0.85, 0.70)
        case .winter: return rgb(0.65, 0.78, 1.0)
        }
    }
    var sunMul: CGFloat {
        switch self {
        case .spring: return 1.0
        case .summer: return 1.12
        case .autumn: return 0.92
        case .winter: return 0.82
        }
    }
}

enum SeasonFX {
    static func system(for s: Season) -> SCNParticleSystem? {
        let box = V3(28, 0.2, 28)
        switch s {
        case .spring:
            return Particles.make(image: Particles.petal, color: rgb(1.0, 0.78, 0.86), size: 0.09, sizeVar: 0.04,
                                  rate: 26, life: 9, velocity: 0.9, velVar: 0.4, dir: simd_normalize(V3(0.1, -1, 0.8)),
                                  spread: 40, box: box, spin: 2)
        case .summer:
            return Particles.make(image: Particles.soft, color: rgb(1.0, 0.95, 0.6, 0.7), size: 0.05, sizeVar: 0.03,
                                  rate: 8, life: 9, velocity: 0.35, velVar: 0.2, dir: simd_normalize(V3(0, -0.3, 1)),
                                  spread: 90, box: V3(28, 4, 28), additive: true)
        case .autumn:
            return Particles.make(image: Particles.leaf, color: rgb(0.88, 0.42, 0.10), size: 0.14, sizeVar: 0.06,
                                  rate: 18, life: 10, velocity: 1.1, velVar: 0.5, dir: simd_normalize(V3(0.2, -1, 0.9)),
                                  spread: 35, box: box, spin: 3)
        case .winter:
            return Particles.make(image: Particles.soft, color: .white, size: 0.07, sizeVar: 0.04,
                                  rate: 140, life: 9, velocity: 1.5, velVar: 0.6, dir: simd_normalize(V3(0.0, -1, 0.6)),
                                  spread: 25, box: box)
        }
    }
}
