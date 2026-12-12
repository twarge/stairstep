import CoreGraphics
import Foundation
import StairsCore
import SwiftUI

#if os(macOS)
import AppKit
#elseif os(iOS)
import GameController
import UIKit
#endif

/// Plays the haptics of the slider that places the section plane: a tick as
/// its thumb drops into a round value's detent, and a firmer tap as it drops
/// into zero's or meets an end of the model (`StepSliderDetents` says where
/// those are, `StepSnapFeedback` when one earns a tap).
///
/// On a Mac they play on a Force Touch trackpad, the tick as an alignment
/// tap and the firmer one as a level change; the system plays nothing while
/// no finger is on the trackpad, and nothing from a mouse. On iPad and iPhone
/// they go to feedback generators on a view under the slider, the tick as a
/// canvas alignment and the firmer one as a rigid impact, and the system
/// picks what plays them: on an iPad, which has no haptic engine of its own,
/// an Apple Pencil Pro or a trackpad that can. visionOS has no such
/// generators, and plays none.
@MainActor
final class StepSliderHaptics {
    private var feedback = StepSnapFeedback()

    #if os(iOS)
    /// The view under the slider, which the generators play for.
    private weak var view: UIView?
    private var tickGenerator: UICanvasFeedbackGenerator?
    private var stopGenerator: UIImpactFeedbackGenerator?

    func attach(to view: UIView) {
        guard view !== self.view else {
            return
        }
        self.view = view
        tickGenerator = nil
        stopGenerator = nil
    }
    #endif

    /// A drag begins with the thumb on `landing`, which takes no tap for
    /// being there.
    func dragBegan(on landing: StepSliderDetents.Landing) {
        _ = feedback.snapped(to: Self.target(of: landing), at: Self.now, interacting: false)
        prepare()
    }

    /// The drag has the thumb on `landing` now.
    func dragged(to landing: StepSliderDetents.Landing) {
        // Only the round values' ticks keep to a pace: zero and the ends are
        // where a thrown thumb comes to rest, and their tap must not be lost
        // to a tick just before.
        let landed = feedback.snapped(
            to: Self.target(of: landing),
            at: Self.now,
            interacting: true,
            paced: landing.stop == .round
        )
        guard landed, let stop = landing.stop else {
            return
        }
        play(stop)
    }

    private static var now: TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    /// A stop is the offset it puts the plane at; between stops the thumb is
    /// on none.
    private static func target(of landing: StepSliderDetents.Landing) -> StepSnapTarget? {
        landing.stop == nil ? nil : .sectionOffset(Float(landing.value))
    }

    private func play(_ stop: StepSliderDetents.Stop) {
        #if os(macOS)
        let pattern: NSHapticFeedbackManager.FeedbackPattern = switch stop {
        case .round: .alignment
        case .zero, .end: .levelChange
        }
        // Now rather than at the next draw: the tap belongs to the finger's
        // move, not to the canvas catching up with it.
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
        #elseif os(iOS)
        guard let view else {
            return
        }
        let point = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        switch stop {
        case .round:
            let generator = canvasGenerator(for: view)
            generator.alignmentOccurred(at: point)
            // Ready for the next, which a drag along the track brings soon.
            generator.prepare()
        case .zero, .end:
            impactGenerator(for: view).impactOccurred(at: point)
        }
        #endif
    }

    /// Readies the haptic engine as a drag starts, so its first tap isn't late.
    private func prepare() {
        #if os(iOS)
        guard let view else {
            return
        }
        canvasGenerator(for: view).prepare()
        impactGenerator(for: view).prepare()
        #endif
    }

    #if os(iOS)
    private func canvasGenerator(for view: UIView) -> UICanvasFeedbackGenerator {
        if let tickGenerator {
            return tickGenerator
        }
        let made = UICanvasFeedbackGenerator(view: view)
        tickGenerator = made
        return made
    }

    private func impactGenerator(for view: UIView) -> UIImpactFeedbackGenerator {
        if let stopGenerator {
            return stopGenerator
        }
        let made = UIImpactFeedbackGenerator(style: .rigid, view: view)
        stopGenerator = made
        return made
    }
    #endif
}

/// What the keys and buttons say of a change to the slider's value. Both are
/// read as the value changes, so Option can be pressed or let go part-way
/// through a drag.
@MainActor
enum StepSliderPointer {
    /// Whether Option is held, which frees the thumb from its detents.
    static var holdsOption: Bool {
        #if os(macOS)
        return NSEvent.modifierFlags.contains(.option)
        #elseif os(iOS)
        // A hardware keyboard's Option, on either side. With no keyboard
        // there is no key to hold, and the detents stay.
        let keys = GCKeyboard.coalesced?.keyboardInput
        return keys?.button(forKeyCode: .leftAlt)?.isPressed == true
            || keys?.button(forKeyCode: .rightAlt)?.isPressed == true
        #else
        return false
        #endif
    }

    /// Whether the change comes from a pointer on the track rather than from
    /// the keyboard, whose steps can be finer than a detent's reach: a detent
    /// would take each one back, and hold the thumb for good.
    static var isDown: Bool {
        #if os(macOS)
        return NSEvent.pressedMouseButtons & 1 != 0
        #else
        return true
        #endif
    }
}

#if os(iOS)
/// A clear view for the slider's feedback generators to play on. They want a
/// UIKit view, and SwiftUI's slider offers none.
private struct StepSliderHapticSurface: UIViewRepresentable {
    let haptics: StepSliderHaptics

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        haptics.attach(to: view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        haptics.attach(to: view)
    }
}
#endif

extension View {
    /// Lays the view `haptics` plays on under this one. Only iPad and iPhone
    /// play a tap for a view; elsewhere this is the view itself.
    func hapticSurface(for haptics: StepSliderHaptics) -> some View {
        #if os(iOS)
        background {
            StepSliderHapticSurface(haptics: haptics)
                .allowsHitTesting(false)
        }
        #else
        self
        #endif
    }
}
