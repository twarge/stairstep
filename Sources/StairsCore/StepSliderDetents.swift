import Foundation

/// The detents of the slider that places the section plane along an axis:
/// places that hold the thumb as a drag passes close, so a round position is
/// landed on rather than aimed at. Zero has a deep one, where the range runs
/// either side of it, and round values light ones: the multiples of the
/// smallest of 1, 2 or 5 times a power of ten that leaves them at least
/// `roundSpacing` points apart, so there are as many as the track has room
/// for and never so many that they run together.
///
/// A detent's reach is so many points of the track to each side of it, so it
/// feels the same whatever the model's size and however wide the slider.
public struct StepSliderDetents: Sendable {
    /// A place the thumb stops at.
    public enum Stop: Equatable, Sendable {
        /// A round value's detent.
        case round
        /// Zero's detent, where the range runs either side of it.
        case zero
        /// An end of the range: no detent, but as far as the thumb goes.
        case end
    }

    /// Where a drag puts the thumb: the value, and the stop it is at there,
    /// if it is at one.
    public struct Landing: Equatable, Sendable {
        public let value: Double
        public let stop: Stop?

        public init(value: Double, stop: Stop?) {
            self.value = value
            self.stop = stop
        }
    }

    /// Points of track to each side of zero that hold the thumb there.
    public static let zeroReach: Double = 8
    /// The same for a round value.
    public static let roundReach: Double = 2.5
    /// The least distance, in points of track, between one round value's
    /// detent and the next: over half the track between them is free.
    public static let roundSpacing: Double = 12

    private let range: ClosedRange<Double>
    /// The distance between round values, in the slider's units; zero when
    /// the slider has no detents.
    public let roundStep: Double
    /// Reaches in the slider's units.
    private let roundReach: Double
    private let zeroReach: Double

    /// The detents of a slider over `range` whose thumb travels `trackWidth`
    /// points. A track of no length has none.
    public init(range: ClosedRange<Double>, trackWidth: Double) {
        self.range = range
        let span = range.upperBound - range.lowerBound
        guard trackWidth.isFinite, trackWidth > 0, span.isFinite, span > 0 else {
            roundStep = 0
            roundReach = 0
            zeroReach = 0
            return
        }
        let unitsPerPoint = span / trackWidth
        roundStep = Self.roundStep(atLeast: Self.roundSpacing * unitsPerPoint)
        roundReach = Self.roundReach * unitsPerPoint
        if range.lowerBound < 0, range.upperBound > 0 {
            // No further than halfway to the nearer end, so there is track
            // left on which to stop short of it.
            zeroReach = min(Self.zeroReach * unitsPerPoint, min(-range.lowerBound, range.upperBound) / 2)
        } else {
            zeroReach = 0
        }
    }

    /// Where the thumb goes for a pointer at `raw` along the track, in the
    /// slider's units: into zero's detent, into a round value's, or to `raw`
    /// itself. A pointer at or past an end of the range puts the thumb on
    /// that end, which can always be got to. A `free` drag has no detents:
    /// the thumb goes where the pointer is, and stops only at the ends.
    public func landing(for raw: Double, free: Bool = false) -> Landing {
        guard raw > range.lowerBound else {
            return Landing(value: range.lowerBound, stop: .end)
        }
        guard raw < range.upperBound else {
            return Landing(value: range.upperBound, stop: .end)
        }
        guard !free, roundStep > 0 else {
            return Landing(value: raw, stop: nil)
        }
        if zeroReach > 0 {
            if abs(raw) <= zeroReach {
                return Landing(value: 0, stop: .zero)
            }
            // Zero is its own detent's to hold, not a round value's.
            if abs(raw) < roundStep / 2 {
                return Landing(value: raw, stop: nil)
            }
        }
        let round = (raw / roundStep).rounded() * roundStep
        guard abs(raw - round) <= roundReach, round > range.lowerBound, round < range.upperBound else {
            return Landing(value: raw, stop: nil)
        }
        return Landing(value: round, stop: .round)
    }

    /// The landing of a thumb at rest on `value`: at a stop only when it is
    /// on it, give or take what a `Float` keeps of a position, and not for
    /// being within its reach.
    public func landing(at value: Double) -> Landing {
        let near = landing(for: value)
        guard abs(near.value - value) <= max(abs(value), 1) * 1e-6 else {
            return Landing(value: value, stop: nil)
        }
        return near
    }

    /// The smallest of 1, 2 or 5 times a power of ten that is at least
    /// `minimum`; zero when there is none.
    static func roundStep(atLeast minimum: Double) -> Double {
        guard minimum.isFinite, minimum > 0 else {
            return 0
        }
        let magnitude = pow(10, floor(log10(minimum)))
        let normalized = minimum / magnitude
        // A hair of slack, so that a minimum of exactly 2 is 2 and not 5.
        for candidate in [1.0, 2.0, 5.0] where normalized <= candidate * (1 + 1e-9) {
            return candidate * magnitude
        }
        return 10 * magnitude
    }
}
