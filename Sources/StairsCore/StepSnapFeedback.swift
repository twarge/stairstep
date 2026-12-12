import Foundation
import simd

/// What a snap landed on, for telling one landing from the next: the vertex,
/// edge or face under the measuring cursor, or the offset a dragged section
/// plane snapped to. Along an edge and across a face the snapped point moves
/// with the pointer, so it is the edge or the face that counts there, not the
/// point.
public enum StepSnapTarget: Equatable, Sendable {
    case vertex(SIMD3<Float>)
    case edge(StepLineSegment?)
    /// A face, by its region in the snap model.
    case face(region: Int?)
    /// A section plane's offset along its axis: a vertex's that a drag of
    /// the plane snapped to, rounded as `init(sectionOffset:modelSize:)`
    /// rounds it, or a detent's on the position slider (`StepSliderDetents`).
    case sectionOffset(Float)
}

public extension StepSnapTarget {
    /// The target the measuring cursor's snap is on.
    init(_ snap: StepSnapResult) {
        switch snap.kind {
        case .vertex:
            self = .vertex(snap.point)
        case .edge:
            self = .edge(snap.edge)
        case .face:
            self = .face(region: snap.regionID)
        }
    }

    /// The target a section plane is on when it snaps to a vertex at `offset`,
    /// in a model `modelSize` across. The vertices of one flat face can differ
    /// in the last bits of their coordinate, and which of them the plane snaps
    /// to changes along a drag, so offsets within a ten-thousandth of the
    /// model's size are one target.
    init(sectionOffset offset: Float, modelSize: Float) {
        let step = max(modelSize * 1e-4, 1e-7)
        self = .sectionOffset((offset / step).rounded() * step)
    }
}

/// When a snap earns a tap: each time the measuring cursor lands on a vertex,
/// an edge or a face, each time a drag brings the section plane onto a
/// vertex's offset, as a drag in Keynote taps at each guide it meets, and
/// each time the position slider's thumb drops into a detent. Moving
/// the pointer about with the ruler put away takes no tap; nor does sliding
/// along an edge or across a face, or a plane resting where it snapped.
///
/// Two limits keep a sweep from buzzing: no tap comes sooner than
/// `minimumInterval` after the last, so a sweep across a row of close edges
/// taps at a steady pace rather than at every edge; and a target takes no tap
/// again for `repeatInterval` after its last, so a pointer resting where the
/// snap flickers, between two faces at a silhouette or on and off at the edge
/// of a snap radius, taps once for each.
public struct StepSnapFeedback: Sendable {
    public static let minimumInterval: TimeInterval = 0.07
    public static let repeatInterval: TimeInterval = 0.5

    /// The target the snap is on, whether or not it took a tap.
    private var current: StepSnapTarget?
    /// The taps of the last `repeatInterval`, oldest first.
    private var recentTaps: [(target: StepSnapTarget, time: TimeInterval)] = []

    public init() {}

    /// The snap is on `target` now (nil: on none, the cursor off the model or
    /// gone from the canvas, or the plane moving freely), at `time` in
    /// seconds; `interacting` says a measurement or a drag of the section
    /// plane is under way. True when that is a landing to tap for.
    ///
    /// `paced` is false for a landing a fast drag must not lose, which is
    /// let off `minimumInterval`: the deep detent at a slider's zero, where
    /// a thumb thrown across the lighter ones comes to rest.
    public mutating func snapped(
        to target: StepSnapTarget?,
        at time: TimeInterval,
        interacting: Bool,
        paced: Bool = true
    ) -> Bool {
        defer { current = target }
        guard interacting, let target, target != current else {
            return false
        }
        recentTaps.removeAll { time - $0.time >= Self.repeatInterval }
        if paced, let last = recentTaps.last, time - last.time < Self.minimumInterval {
            return false
        }
        if recentTaps.contains(where: { $0.target == target }) {
            return false
        }
        recentTaps.append((target, time))
        return true
    }
}
