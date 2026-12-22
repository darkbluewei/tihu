import SwiftUI
import SceneKit
import AppKit

final class InteractiveSCNView: SCNView {
    var onDrag: ((Float, Float) -> Void)?
    var onZoom: ((Float) -> Void)?
    var onToggle: (() -> Void)?
    private var moved: CGFloat = 0

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override func mouseDown(with event: NSEvent) {
        moved = 0
        window?.makeFirstResponder(self)
    }

    override func mouseDragged(with event: NSEvent) {
        moved += abs(event.deltaX) + abs(event.deltaY)
        onDrag?(Float(event.deltaX), Float(event.deltaY))
    }

    override func mouseUp(with event: NSEvent) {
        if moved < 3 { onToggle?() }
    }

    override func rightMouseDragged(with event: NSEvent) {
        onDrag?(Float(event.deltaX), Float(event.deltaY))
    }

    override func scrollWheel(with event: NSEvent) {
        let k: CGFloat = event.hasPreciseScrollingDeltas ? 0.01 : 0.08
        onZoom?(Float(event.scrollingDeltaY * k))
    }

    override func magnify(with event: NSEvent) {
        onZoom?(Float(event.magnification) * 1.6)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49 {        // space
            onToggle?()
        } else {
            super.keyDown(with: event)
        }
    }
}

struct SceneHost: NSViewRepresentable {
    @EnvironmentObject var director: Director
    @EnvironmentObject var state: AppState

    func makeNSView(context: Context) -> InteractiveSCNView {
        let v = InteractiveSCNView(frame: .zero,
                                   options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        v.scene = director.scene
        v.pointOfView = director.cameraNode
        v.backgroundColor = .black
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.allowsCameraControl = false
        v.autoenablesDefaultLighting = false
        v.isPlaying = true
        v.onDrag = { [weak director, weak state] dx, dy in
            guard let director = director, let state = state else { return }
            if state.cameraMode == .tour { state.cameraMode = .free }
            director.rig.drag(dx: dx, dy: dy)
        }
        v.onZoom = { [weak director, weak state] amount in
            guard let director = director, let state = state else { return }
            if state.cameraMode == .tour { state.cameraMode = .free }
            director.rig.zoom(amount)
        }
        v.onToggle = { [weak state] in
            guard let state = state else { return }
            state.cameraMode = (state.cameraMode == .tour) ? .free : .tour
        }
        director.attach(view: v)
        return v
    }

    func updateNSView(_ nsView: InteractiveSCNView, context: Context) {}
}
