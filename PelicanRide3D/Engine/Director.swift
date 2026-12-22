import SceneKit
import SwiftUI
import Combine
import QuartzCore
import simd

/// Owns the SceneKit scene. Drives the rider, camera, world treadmill, world / season auto-cycling,
/// cross-fade transitions and the Metal post-processing technique.
final class Director: NSObject, ObservableObject {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    let rider = Rider()
    let rig = CameraRig()

    private var worlds: [WorldID: World] = [:]
    private var active: World?
    private var fadingOut: World?
    private var transition: Float = 1
    private var envSwapped = true

    private weak var view: SCNView?
    private var state: AppState?
    private var cancellables = Set<AnyCancellable>()
    private var timer: Timer?
    private var lastTime = CACurrentMediaTime()
    private var time: Float = 0
    private var speed: Float = 5
    private var worldClock: Float = 0
    private var seasonClock: Float = 0
    private var currentSeason: Season = .spring
    private let particleHost = SCNNode()
    private var technique: SCNTechnique?
    private var techniqueName = ""
    private var sunVis: Float = 0
    private var sunTarget: Float = 0
    private var frame = 0
    private var bound = false

    private let worldDuration: Float = 75
    private let seasonDuration: Float = 50
    private let fadeDuration: Float = 3.2

    override init() {
        super.init()
        setupScene()
    }

    // MARK: setup

    private func setupScene() {
        let cam = SCNCamera()
        cam.zNear = 0.1
        cam.zFar = 500
        cam.fieldOfView = 52
        cam.wantsHDR = true
        cam.bloomIntensity = 0.9
        cam.bloomThreshold = 0.8
        cam.bloomBlurRadius = 14
        cam.wantsExposureAdaptation = false
        cam.screenSpaceAmbientOcclusionIntensity = 0.7
        cam.screenSpaceAmbientOcclusionRadius = 0.6
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)
        scene.rootNode.addChildNode(rider.root)
        particleHost.simdPosition = V3(0, 9, -3)
        scene.rootNode.addChildNode(particleHost)
        rig.apply(to: cameraNode)
    }

    func attach(view: SCNView) {
        self.view = view
    }

    func bind(state: AppState) {
        if bound { return }
        bound = true
        self.state = state
        currentSeason = state.season

        let first = world(state.world)
        activate(first, immediate: true)
        rider.apply(state.outfit)
        applySeasonParticles(state.season)

        state.$world.removeDuplicates().sink { [weak self] id in self?.requestWorld(id) }.store(in: &cancellables)
        state.$season.removeDuplicates().sink { [weak self] s in self?.applySeason(s) }.store(in: &cancellables)
        state.$outfit.removeDuplicates().sink { [weak self] o in self?.rider.apply(o) }.store(in: &cancellables)

        // build the remaining worlds one by one in the background of the first minute
        for (i, id) in WorldID.allCases.enumerated() where id != state.world {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0 + Double(i) * 1.5) { [weak self] in
                _ = self?.world(id)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { state.loading = false }

        timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
        if let t = timer { RunLoop.main.add(t, forMode: .common) }
        lastTime = CACurrentMediaTime()
    }

    // MARK: worlds

    private func world(_ id: WorldID) -> World {
        if let w = worlds[id] { return w }
        let w: World
        switch id {
        case .jiangnan: w = JiangnanWorld()
        case .chinatown: w = ChinatownWorld()
        case .rainSnow: w = RainSnowWorld()
        case .cyberpunk: w = CyberpunkWorld()
        case .seaside: w = SeasideWorld()
        }
        w.build()
        w.setSeason(currentSeason)
        w.setFade(1)
        worlds[id] = w
        return w
    }

    private func activate(_ w: World, immediate: Bool) {
        scene.rootNode.insertChildNode(w.root, at: 0)
        active = w
        w.setFade(immediate ? 1 : 0)
        applyEnvironment(w)
    }

    private func requestWorld(_ id: WorldID) {
        if let a = active, a.id == id { return }
        finishTransition()
        let nw = world(id)
        nw.setSeason(currentSeason)
        scene.rootNode.insertChildNode(nw.root, at: 0)
        nw.setFade(0)
        fadingOut = active
        active = nw
        transition = 0
        envSwapped = false
        worldClock = 0
    }

    private func finishTransition() {
        if let old = fadingOut {
            old.root.removeFromParentNode()
            old.setFade(1)
            fadingOut = nil
        }
        active?.setFade(1)
        if !envSwapped, let a = active {
            applyEnvironment(a)
            envSwapped = true
        }
        transition = 1
    }

    private func applyEnvironment(_ w: World) {
        scene.background.contents = w.skyImage
        scene.lightingEnvironment.contents = w.iblImage
        scene.lightingEnvironment.intensity = w.iblIntensity
        scene.fogColor = w.fogColor
        scene.fogStartDistance = w.fogStart
        scene.fogEndDistance = w.fogEnd
        scene.fogDensityExponent = w.fogExp
        setTechnique(w.fxName)
    }

    private func setTechnique(_ frag: String) {
        if frag == techniqueName { return }
        techniqueName = frag
        let dict: [String: Any] = [
            "passes": [
                "fx": [
                    "draw": "DRAW_QUAD",
                    "metalVertexShader": "fxVertex",
                    "metalFragmentShader": frag,
                    "inputs": ["colorSampler": "COLOR"],
                    "outputs": ["color": "COLOR"]
                ] as [String: Any]
            ],
            "sequence": ["fx"],
            "symbols": [
                "sun": ["type": "vec3"],
                "time": ["type": "float"]
            ]
        ]
        technique = SCNTechnique(dictionary: dict)
        view?.technique = technique
    }

    // MARK: seasons

    private func applySeason(_ s: Season) {
        currentSeason = s
        for w in worlds.values { w.setSeason(s) }
        applySeasonParticles(s)
    }

    private func applySeasonParticles(_ s: Season) {
        particleHost.removeAllParticleSystems()
        if let p = SeasonFX.system(for: s) { particleHost.addParticleSystem(p) }
    }

    // MARK: frame loop

    private func tick() {
        let now = CACurrentMediaTime()
        var dt = Float(now - lastTime)
        lastTime = now
        dt = min(max(dt, 0), 0.05)
        if dt <= 0 { return }
        frame += 1
        time += dt

        let target = active?.speed ?? 5
        speed += (target - speed) * min(1, dt * 1.5)
        rider.update(dt: dt, time: time, speed: speed)

        active?.update(dt: dt, speed: speed, time: time)
        fadingOut?.update(dt: dt, speed: speed, time: time)

        if transition < 1 {
            transition = min(1, transition + dt / fadeDuration)
            let s = CGFloat(transition * transition * (3 - 2 * transition))
            active?.setFade(s)
            fadingOut?.setFade(1 - s)
            if !envSwapped && transition >= 0.5, let a = active {
                applyEnvironment(a)
                envSwapped = true
            }
            if transition >= 1 { finishTransition() }
        }

        let mode = state?.cameraMode ?? .tour
        rig.update(dt: dt, mode: mode)
        rig.apply(to: cameraNode)

        if let st = state {
            if st.autoWorld && transition >= 1 {
                worldClock += dt
                if worldClock >= worldDuration { worldClock = 0; st.world = st.world.next }
            }
            if st.autoSeason {
                seasonClock += dt
                if seasonClock >= seasonDuration { seasonClock = 0; st.season = st.season.next }
            }
        }
        updateTechnique(dt: dt)
    }

    private func updateTechnique(dt: Float) {
        guard let view = view, let tech = technique, let w = active else { return }
        var amount: Float = 0
        var uv = V2(0.5, 0.5)
        if let sd = w.sunToward, w.sunGlow > 0, view.bounds.width > 1 {
            let cam = cameraNode.simdWorldPosition
            let far = cam + sd * 300
            let fwd = cameraNode.simdWorldFront
            if simd_dot(sd, fwd) > 0.05 {
                let p = view.projectPoint(sv(far))
                let u = Float(p.x / view.bounds.width)
                let v = Float(1 - p.y / view.bounds.height)
                uv = V2(u, v)
                let e1: Float = smoothf(-0.1, 0.1, u) * smoothf(-0.1, 0.1, 1 - u)
                let e2: Float = smoothf(-0.1, 0.1, v) * smoothf(-0.1, 0.1, 1 - v)
                let edge: Float = e1 * e2
                if frame % 4 == 0 {
                    let hits = scene.rootNode.hitTestWithSegment(from: sv(cam), to: sv(far), options: [
                        SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.any.rawValue,
                        SCNHitTestOption.ignoreHiddenNodes.rawValue: true
                    ])
                    sunTarget = hits.isEmpty ? 1 : 0
                }
                sunVis += (sunTarget - sunVis) * min(1, dt * 6)
                amount = w.sunGlow * edge * sunVis
            }
        }
        tech.setObject(NSValue(scnVector3: SCNVector3(x: CGFloat(uv.x), y: CGFloat(uv.y), z: CGFloat(amount))),
                       forKeyedSubscript: "sun" as NSString)
        tech.setObject(NSNumber(value: time), forKeyedSubscript: "time" as NSString)
    }
}
