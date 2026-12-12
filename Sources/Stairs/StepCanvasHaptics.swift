import CoreGraphics
import Foundation
import StairsCore

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Plays a canvas's haptics: a tap as the measuring cursor lands on a vertex,
/// an edge or a face, and as a drag brings the section plane onto a vertex's
/// offset (`StepSnapFeedback` decides when).
///
/// On a Mac the tap plays on a Force Touch trackpad as an alignment tap, as
/// Keynote's guides do; the system plays nothing while no finger is on the
/// trackpad, and nothing from a mouse. On iPad and iPhone it goes to a canvas
/// feedback generator on the canvas's view, at the place it happened, and the
/// system picks what plays it: on an iPad, which has no haptic engine of its
/// own, an Apple Pencil Pro or a trackpad. visionOS has no such generator, and
/// plays none. There is no setting for them here: the system's own governs.
@MainActor
final class StepCanvasHaptics {
    private var snapFeedback = StepSnapFeedback()

    #if !os(macOS)
    /// The canvas's view, which the generator plays for: Apple Pencil Pro
    /// takes a tap only from a generator on the view it is over.
    private weak var view: UIView?
    #endif
    #if os(iOS)
    private var generator: UICanvasFeedbackGenerator?
    /// When a snap was last reported, for telling a drag or a hover that is
    /// starting from one that goes on.
    private var lastReport: TimeInterval?
    /// How long without a report before the next counts as a start.
    private static let pause: TimeInterval = 1
    #endif

    #if !os(macOS)
    /// The view the canvas's touches and hover land in, where a tap's
    /// location is.
    func attach(to view: UIView) {
        guard view !== self.view else {
            return
        }
        self.view = view
        #if os(iOS)
        generator = nil
        #endif
    }
    #endif

    /// The measuring cursor moved to `location` in the canvas's view and
    /// snapped to `snap` there (nil: it is off the model, or it left the
    /// canvas, with `location` nil). `measuring` says the ruler is out, the
    /// only time the cursor's snap taps.
    func cursorSnapped(to snap: StepSnapResult?, at location: CGPoint?, measuring: Bool) {
        snapped(to: snap.map(StepSnapTarget.init), at: location, interacting: measuring)
    }

    /// A drag moved the section plane, the pointer at `location` in the
    /// canvas's view, and the plane snapped to a vertex at `offset` (nil: it
    /// is near none, and moves freely) in a model `modelSize` across.
    func sectionPlaneSnapped(to offset: Float?, modelSize: Float, at location: CGPoint) {
        snapped(
            to: offset.map { StepSnapTarget(sectionOffset: $0, modelSize: modelSize) },
            at: location,
            interacting: true
        )
    }

    private func snapped(to target: StepSnapTarget?, at location: CGPoint?, interacting: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        if interacting {
            prepare(at: now)
        }
        guard snapFeedback.snapped(to: target, at: now, interacting: interacting) else {
            return
        }
        play(at: location)
    }

    /// Plays the tap at `location` in the canvas's view.
    private func play(at location: CGPoint?) {
        #if os(macOS)
        // Now rather than at the next draw: the highlight and the plane are
        // drawn by SceneKit or RealityKit, and a pointer move need not put
        // the window through AppKit's display cycle at all.
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        #elseif os(iOS)
        guard let generator = canvasGenerator(), let view else {
            return
        }
        generator.alignmentOccurred(at: location ?? CGPoint(x: view.bounds.midX, y: view.bounds.midY))
        // Ready for the next, which a drag across a model's vertices brings soon.
        generator.prepare()
        #endif
    }

    /// Readies the haptic engine as a drag or a hover starts, which is the
    /// first report after a pause, so its first tap isn't late. The engine
    /// stays ready for seconds, not for as long as the ruler is out.
    private func prepare(at time: TimeInterval) {
        #if os(iOS)
        defer { lastReport = time }
        if let lastReport, time - lastReport < Self.pause {
            return
        }
        canvasGenerator()?.prepare()
        #endif
    }

    #if os(iOS)
    private func canvasGenerator() -> UICanvasFeedbackGenerator? {
        if let generator {
            return generator
        }
        guard let view else {
            return nil
        }
        let made = UICanvasFeedbackGenerator(view: view)
        generator = made
        return made
    }
    #endif
}
