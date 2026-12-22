import SceneKit
import AppKit

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
}

extension NSColor {
    convenience init(rgbArray a: [Double]) {
        let r = a.count > 0 ? a[0] : 0.5
        let g = a.count > 1 ? a[1] : 0.5
        let b = a.count > 2 ? a[2] : 0.5
        self.init(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1)
    }

    func mixed(with other: NSColor, _ t: CGFloat) -> NSColor {
        let a = self.usingColorSpace(.sRGB) ?? self
        let b = other.usingColorSpace(.sRGB) ?? other
        let r = a.redComponent + (b.redComponent - a.redComponent) * t
        let g = a.greenComponent + (b.greenComponent - a.greenComponent) * t
        let bl = a.blueComponent + (b.blueComponent - a.blueComponent) * t
        return NSColor(srgbRed: r, green: g, blue: bl, alpha: 1)
    }
}

enum ShaderMods {
    /// Soft fresnel rim to fake fluffy down on feathers.
    static let fuzz = """
    #pragma body
    float rim = pow(1.0 - saturate(dot(normalize(_surface.normal), normalize(_surface.view))), 3.0);
    _surface.diffuse.rgb += float3(0.10, 0.09, 0.08) * rim;
    """

    /// Vertex waves along the plane normal (SCNPlane local +Z).
    static func waves(amp: Float, freq: Float, speed: Float) -> String {
        """
        #pragma body
        float t = scn_frame.time;
        float x = _geometry.position.x;
        float y = _geometry.position.y;
        float h = sin(x * \(freq) + t * \(speed)) * \(amp)
                + sin(y * \(freq * 1.3) - t * \(speed * 1.2)) * \(amp * 0.7)
                + sin((x + y) * \(freq * 2.1) + t * \(speed * 1.9)) * \(amp * 0.3);
        _geometry.position.z += h;
        """
    }
}

enum M {
    static func num(_ v: CGFloat) -> NSNumber { NSNumber(value: Double(v)) }

    static func pbr(_ c: NSColor, metal: CGFloat = 0, rough: CGFloat = 0.6) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = c
        m.metalness.contents = num(metal)
        m.roughness.contents = num(rough)
        return m
    }

    /// Unlit emissive colour (neon, lanterns, lamps). Intensity above 1 feeds the bloom.
    static func glow(_ c: NSColor, intensity: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = c
        m.diffuse.intensity = intensity
        return m
    }

    static func additive(_ image: CGImage, _ c: NSColor, intensity: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = image
        m.multiply.contents = c
        m.diffuse.intensity = intensity
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.isDoubleSided = true
        return m
    }

    static func unlitTexture(_ img: CGImage, intensity: CGFloat = 1.2) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = img
        m.diffuse.intensity = intensity
        m.isDoubleSided = true
        return m
    }

    static func tile(_ m: SCNMaterial, _ sx: CGFloat, _ sy: CGFloat) {
        for p in [m.diffuse, m.normal, m.emission, m.roughness, m.metalness] {
            p.wrapS = .repeat
            p.wrapT = .repeat
            p.contentsTransform = SCNMatrix4MakeScale(sx, sy, 1)
        }
    }

    static func textured(_ img: CGImage, repeatX: CGFloat = 1, repeatY: CGFloat = 1, rough: CGFloat = 0.7,
                         metal: CGFloat = 0, normal: CGImage? = nil, normalScale: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = img
        m.roughness.contents = num(rough)
        m.metalness.contents = num(metal)
        if let n = normal {
            m.normal.contents = n
            m.normal.intensity = normalScale
        }
        tile(m, repeatX, repeatY)
        return m
    }

    /// Facade with emissive windows.
    static func litFacade(_ pair: (CGImage, CGImage), repeatX: CGFloat = 1, repeatY: CGFloat = 1, emission: CGFloat = 1.4) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = pair.0
        m.emission.contents = pair.1
        m.emission.intensity = emission
        m.roughness.contents = num(0.7)
        m.metalness.contents = num(0.1)
        tile(m, repeatX, repeatY)
        return m
    }

    static func feather() -> SCNMaterial {
        let m = pbr(rgb(0.97, 0.95, 0.91), metal: 0, rough: 0.85)
        m.normal.contents = TexKit.featherNormal(256)
        m.normal.intensity = 0.9
        tile(m, 4, 4)
        m.shaderModifiers = [.surface: ShaderMods.fuzz]
        return m
    }

    static func water(color: NSColor, rough: CGFloat, waveAmp: Float, repeatX: CGFloat, repeatY: CGFloat) -> SCNMaterial {
        let m = pbr(color, metal: 0.05, rough: rough)
        m.normal.contents = TexKit.waterNormal(256)
        m.normal.intensity = 0.8
        tile(m, repeatX, repeatY)
        m.isDoubleSided = true
        m.shaderModifiers = [.geometry: ShaderMods.waves(amp: waveAmp, freq: 0.55, speed: 1.4)]
        return m
    }
}
