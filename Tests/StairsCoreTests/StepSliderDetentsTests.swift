import Foundation
import Testing
@testable import StairsCore

/// The position slider's detents hold its thumb as a drag passes close: zero
/// from further off, each round value from nearer, and nothing between them.
/// The ends of the range can always be reached, and Option frees the thumb.
struct StepSliderDetentsTests {
    private typealias Landing = StepSliderDetents.Landing

    /// A track of 400 points over a model 200 across: two points to the
    /// unit, so the round values are the tens, each reaching 1.25 to either
    /// side, and zero reaches 4.
    private let detents = StepSliderDetents(range: -100...100, trackWidth: 400)

    @Test func zeroHoldsTheThumbFromFurtherOffThanARoundValueDoes() {
        #expect(detents.landing(for: 3.9) == Landing(value: 0, stop: .zero))
        #expect(detents.landing(for: -3.9) == Landing(value: 0, stop: .zero))
        #expect(detents.landing(for: 4.1) == Landing(value: 4.1, stop: nil))

        #expect(detents.landing(for: 31.2) == Landing(value: 30, stop: .round))
        #expect(detents.landing(for: 28.8) == Landing(value: 30, stop: .round))
        #expect(detents.landing(for: -71.2) == Landing(value: -70, stop: .round))
        #expect(detents.landing(for: 31.3) == Landing(value: 31.3, stop: nil))
        #expect(detents.landing(for: 33.9) == Landing(value: 33.9, stop: nil), "zero would have held it")
    }

    @Test func betweenDetentsTheThumbGoesWhereThePointerIs() {
        #expect(detents.landing(for: 23.7) == Landing(value: 23.7, stop: nil))
        #expect(detents.landing(for: -77.7) == Landing(value: -77.7, stop: nil))
        #expect(detents.landing(for: 35) == Landing(value: 35, stop: nil), "midway")
    }

    @Test func roundValuesAreAsCloseAsTheTrackHasRoomFor() {
        func step(_ range: ClosedRange<Double>, trackWidth: Double) -> Double {
            StepSliderDetents(range: range, trackWidth: trackWidth).roundStep
        }

        // Twelve points of track at the least from one to the next.
        #expect(step(-100...100, trackWidth: 400) == 10)
        #expect(step(-100...100, trackWidth: 200) == 20)
        #expect(step(-100...100, trackWidth: 100) == 50)
        #expect(step(-100...100, trackWidth: 1_200) == 2)
        #expect(step(-100...100, trackWidth: 2_400) == 1)
        #expect(step(-100...100, trackWidth: 2_500) == 1)
        // A model a few tenths of a millimetre across, and one of kilometres.
        #expect(abs(step(0...0.3, trackWidth: 300) - 0.02) < 1e-12)
        #expect(step(0...3_000_000, trackWidth: 300) == 200_000)
    }

    @Test func aReachIsSoManyPointsHoweverLargeTheModel() {
        // The same track over a model ten times the size: the hundreds.
        let large = StepSliderDetents(range: -1_000...1_000, trackWidth: 400)
        #expect(large.landing(for: 39) == Landing(value: 0, stop: .zero))
        #expect(large.landing(for: 41) == Landing(value: 41, stop: nil))
        #expect(large.landing(for: 312) == Landing(value: 300, stop: .round))
        #expect(large.landing(for: 313) == Landing(value: 313, stop: nil))
    }

    @Test func theEndsCanAlwaysBeReached() {
        // Zero four points from the lower end: its reach stops halfway.
        let lopsided = StepSliderDetents(range: -1...100, trackWidth: 404)
        #expect(lopsided.landing(for: -1) == Landing(value: -1, stop: .end))
        #expect(lopsided.landing(for: -5) == Landing(value: -1, stop: .end), "past the end is the end")
        #expect(lopsided.landing(for: -0.6) == Landing(value: -0.6, stop: nil), "track to stop short on")
        #expect(lopsided.landing(for: -0.4) == Landing(value: 0, stop: .zero))
        // Zero is its own detent's to hold, and no round value's.
        #expect(lopsided.landing(for: 0.6) == Landing(value: 0.6, stop: nil))
        #expect(lopsided.landing(for: 100) == Landing(value: 100, stop: .end))
        #expect(lopsided.landing(for: 110) == Landing(value: 100, stop: .end))
    }

    @Test func aRangeThatStopsAtZeroHasNoDetentThere() {
        // Four points to the unit: the fives, each reaching 0.625.
        let positive = StepSliderDetents(range: 0...100, trackWidth: 400)
        #expect(positive.landing(for: 0.5) == Landing(value: 0.5, stop: nil))
        #expect(positive.landing(for: 1.9) == Landing(value: 1.9, stop: nil), "zero would have held it")
        #expect(positive.landing(for: 0) == Landing(value: 0, stop: .end))
        #expect(positive.landing(for: 5.5) == Landing(value: 5, stop: .round))
        #expect(positive.landing(for: 99.5) == Landing(value: 99.5, stop: nil), "an end holds nothing")
    }

    @Test func aFreeDragStopsOnlyAtTheEnds() {
        #expect(detents.landing(for: 3.9, free: true) == Landing(value: 3.9, stop: nil))
        #expect(detents.landing(for: 30.5, free: true) == Landing(value: 30.5, stop: nil))
        #expect(detents.landing(for: 100, free: true) == Landing(value: 100, stop: .end))
        #expect(detents.landing(for: -120, free: true) == Landing(value: -100, stop: .end))
    }

    @Test func aThumbAtRestIsAtAStopOnlyWhenItIsOnIt() {
        #expect(detents.landing(at: 0) == Landing(value: 0, stop: .zero))
        #expect(detents.landing(at: 3) == Landing(value: 3, stop: nil), "within zero's reach, left there freely")
        #expect(detents.landing(at: 30) == Landing(value: 30, stop: .round))
        #expect(detents.landing(at: 30.5) == Landing(value: 30.5, stop: nil))
        #expect(detents.landing(at: -100) == Landing(value: -100, stop: .end))

        // A position is kept as a Float, which has 0.14 a little off.
        let small = StepSliderDetents(range: 0...0.3, trackWidth: 300)
        let kept = Double(Float(0.14))
        #expect(kept != 0.14)
        #expect(small.landing(at: kept).stop == .round)
    }

    @Test func aTrackWithNoLengthHasNoDetents() {
        // A slider not yet laid out is narrower than its own thumb.
        for width in [0.0, -20, .nan] {
            let flat = StepSliderDetents(range: -100...100, trackWidth: width)
            #expect(flat.roundStep == 0)
            #expect(flat.landing(for: 0.01) == Landing(value: 0.01, stop: nil))
            #expect(flat.landing(for: 30) == Landing(value: 30, stop: nil))
            #expect(flat.landing(for: 100) == Landing(value: 100, stop: .end))
        }
    }
}
