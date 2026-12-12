import CoreGraphics
import Foundation
import Testing
import simd
@testable import StairsCore

// MARK: - Fixture plumbing

/// A flat sheet two hundred across, split down the middle into two faces, with
/// its snap model.
private func sheetSnapModel() -> StepSnapModel? {
    let corners: [(SIMD3<Float>, UInt32)] = [
        (SIMD3(-100, -100, 0), 1), (SIMD3(0, -100, 0), 1), (SIMD3(0, 100, 0), 1), (SIMD3(-100, 100, 0), 1),
        (SIMD3(0, -100, 0), 2), (SIMD3(100, -100, 0), 2), (SIMD3(100, 100, 0), 2), (SIMD3(0, 100, 0), 2)
    ]
    var bounds = StepBounds()
    for (position, _) in corners {
        bounds.include(position)
    }
    let mesh = StepTriangleMesh(
        vertices: corners.map { position, face in
            StepMeshVertex(position: position, normal: SIMD3(0, 0, 1), color: SIMD3(repeating: 1), faceId: face)
        },
        indices: [0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7],
        bounds: bounds,
        materialCount: 1
    )
    return StepSnapModel(mesh: mesh, center: bounds.center)
}

/// The sheet seen from straight above, a point of the view to a unit of the
/// model: a view point is the model's x and y.
private struct SheetScene: StepSnapScene {
    func snapScreenPoint(for worldPoint: SIMD3<Float>) -> SIMD2<Float>? {
        SIMD2(worldPoint.x, worldPoint.y)
    }

    func snapSurfaceHits(at viewPoint: CGPoint) -> [StepSnapSurfaceHit] {
        let point = SIMD3<Float>(Float(viewPoint.x), Float(viewPoint.y), 0)
        guard abs(point.x) <= 100, abs(point.y) <= 100 else {
            return []
        }
        return [StepSnapSurfaceHit(surface: .model, worldPoint: point)]
    }

    var snapCameraPosition: SIMD3<Float>? {
        SIMD3(0, 0, 1_000)
    }
}

// MARK: - Taps

/// A tap each time the measuring cursor lands on a vertex, an edge or a face,
/// and each time a dragged section plane lands on a vertex's offset: none with
/// the ruler put away, none for sliding along an edge or across a face, none
/// while the plane rests where it snapped, and none faster than a steady pace.
@Suite struct StepSnapFeedbackTests {
    private func vertex(_ x: Float, _ y: Float = 0) -> StepSnapTarget {
        .vertex(SIMD3(x, y, 0))
    }

    /// Seconds well past both limits, so a test of one rule isn't held up by
    /// the other.
    private let apart = StepSnapFeedback.repeatInterval + 0.1

    /// Holds the feedback so `#expect` can ask it: the macro can't call a
    /// mutating method on a variable.
    private final class Snap {
        var feedback = StepSnapFeedback()

        func on(
            _ target: StepSnapTarget?,
            at time: TimeInterval,
            interacting: Bool = true,
            paced: Bool = true
        ) -> Bool {
            feedback.snapped(to: target, at: time, interacting: interacting, paced: paced)
        }
    }

    @Test func landingOnATargetWhileMeasuringTaps() {
        let cursor = Snap()
        #expect(!cursor.on(nil, at: 0), "off the model")
        #expect(cursor.on(vertex(1), at: apart))
        #expect(!cursor.on(vertex(1), at: 2 * apart), "still there")
        #expect(cursor.on(vertex(2), at: 3 * apart), "straight on to the next")
        #expect(!cursor.on(nil, at: 4 * apart), "leaving taps nothing")
        #expect(cursor.on(vertex(2), at: 5 * apart), "back on it")
    }

    @Test func movingAboutWithTheRulerPutAwayTakesNoTap() {
        let cursor = Snap()
        #expect(!cursor.on(vertex(1), at: 0, interacting: false))
        #expect(!cursor.on(vertex(2), at: apart, interacting: false))
        // A ruler taken out with the cursor on a vertex has landed nowhere new.
        #expect(!cursor.on(vertex(2), at: 2 * apart))
        #expect(cursor.on(vertex(3), at: 3 * apart))
    }

    @Test func slidingAlongAnEdgeOrAcrossAFaceTapsOnce() {
        let edge = StepLineSegment(start: SIMD3(0, 0, 0), end: SIMD3(10, 0, 0))
        let onEdge = StepSnapTarget(StepSnapResult(point: SIMD3(3, 0, 0), kind: .edge, edge: edge))
        let furtherAlong = StepSnapTarget(StepSnapResult(point: SIMD3(4, 0, 0), kind: .edge, edge: edge))
        let onFace = StepSnapTarget(StepSnapResult(point: SIMD3(3, 2, 0), kind: .face, regionID: 7))
        let furtherAcross = StepSnapTarget(StepSnapResult(point: SIMD3(4, 5, 0), kind: .face, regionID: 7))
        let nextFace = StepSnapTarget(StepSnapResult(point: SIMD3(4, 5, 1), kind: .face, regionID: 8))
        let corner = StepSnapTarget(StepSnapResult(point: SIMD3(10, 0, 0), kind: .vertex))

        let cursor = Snap()
        #expect(cursor.on(onEdge, at: 0))
        #expect(!cursor.on(furtherAlong, at: apart), "the point slides with the pointer")
        #expect(cursor.on(corner, at: 2 * apart), "the vertex at the edge's end")
        #expect(cursor.on(onFace, at: 3 * apart))
        #expect(!cursor.on(furtherAcross, at: 4 * apart))
        #expect(cursor.on(nextFace, at: 5 * apart))
    }

    @MainActor
    @Test func aCursorCrossingAModelTapsAtEachFaceEdgeAndCorner() throws {
        let snapModel = try #require(sheetSnapModel())
        let cursor = Snap()
        var snap: StepSnapResult?
        var time = 0.0

        /// Moves the cursor to a point of the view, a while after its last
        /// move; true when it tapped.
        func move(to x: Double, _ y: Double) -> Bool {
            snap = StepSnapResolver.resolve(
                view: SheetScene(),
                snapModel: snapModel,
                viewPoint: CGPoint(x: x, y: y),
                previous: snap
            )
            time += apart
            return cursor.on(snap.map(StepSnapTarget.init), at: time)
        }

        #expect(!move(to: -150, 0), "off the model")
        #expect(move(to: -60, 0))
        #expect(snap?.kind == .face)
        #expect(!move(to: -60, 40), "across the same face")
        #expect(move(to: -8, 0))
        #expect(snap?.kind == .edge)
        #expect(!move(to: 5, 30), "along the edge between the faces")
        let slid = try #require(snap)
        #expect(slid.kind == .edge && simd_distance(slid.point, SIMD3(0, 30, 0)) < 0.001, "the point slides with the pointer")
        #expect(move(to: 4, 92))
        #expect(snap?.kind == .vertex)
        #expect(move(to: 60, 0))
        #expect(snap?.kind == .face, "the other face")
        #expect(!move(to: 150, 0), "leaving taps nothing")
    }

    @Test func aSweepAcrossCloseVerticesTapsAtASteadyPace() {
        let cursor = Snap()
        // A new vertex every 30 ms.
        let times = (0..<10).map { Double($0) * 0.03 }
        let tapped = times.enumerated().filter { index, time in
            cursor.on(vertex(Float(index)), at: time)
        }.map(\.element)
        #expect(tapped.count < times.count && tapped.count > 1)
        for (earlier, later) in zip(tapped, tapped.dropFirst()) {
            #expect(later - earlier >= StepSnapFeedback.minimumInterval)
        }
    }

    @Test func aPointerAtTheEdgeOfTheSnapTapsOnce() {
        let cursor = Snap()
        #expect(cursor.on(vertex(1), at: 0))
        // The snap flickers off and on as the pointer trembles at its edge.
        #expect(!cursor.on(nil, at: 0.1))
        #expect(!cursor.on(vertex(1), at: 0.2))
        #expect(!cursor.on(nil, at: 0.3))
        #expect(!cursor.on(vertex(1), at: 0.4))
        #expect(!cursor.on(nil, at: 0.5))
        #expect(cursor.on(vertex(1), at: 0.4 + apart), "a deliberate return")
    }

    @Test func aPointerOnASilhouetteTapsOnceForEachFace() {
        let front = StepSnapTarget.face(region: 1)
        let behind = StepSnapTarget.face(region: 2)
        let cursor = Snap()
        #expect(cursor.on(front, at: 0))
        #expect(cursor.on(behind, at: 0.1))
        // The snap flickers between the two as the pointer trembles on the line.
        #expect(!cursor.on(front, at: 0.2))
        #expect(!cursor.on(behind, at: 0.3))
        #expect(!cursor.on(front, at: 0.4))
        #expect(cursor.on(behind, at: 0.4 + apart), "a deliberate return")
    }

    @Test func aDraggedSectionPlaneTapsAsItLandsOnAVertexOffset() {
        func offset(_ value: Float) -> StepSnapTarget {
            StepSnapTarget(sectionOffset: value, modelSize: 100)
        }

        let plane = Snap()
        #expect(!plane.on(nil, at: 0), "moving freely")
        #expect(plane.on(offset(25), at: apart))
        #expect(!plane.on(offset(25), at: 2 * apart), "resting there")
        // Another vertex of the same flat face, a bit off in its coordinate.
        #expect(!plane.on(offset(Float(25).nextUp), at: 3 * apart))
        #expect(!plane.on(nil, at: 4 * apart), "pulled free")
        #expect(plane.on(offset(40), at: 5 * apart), "on to the next")
        #expect(offset(25) != offset(25.1), "a tenth of a millimetre is another place")
    }

    @Test func aSliderThumbThrownAcrossItsDetentsStillTapsWhereItStops() {
        let thumb = Snap()
        // Grabbed at rest on a round value, which takes no tap.
        #expect(!thumb.on(.sectionOffset(-30), at: 0, interacting: false))
        // A round value every 30 ms: the ticks keep to their pace.
        #expect(thumb.on(.sectionOffset(-20), at: 0.03))
        #expect(!thumb.on(.sectionOffset(-10), at: 0.06))
        // Zero right behind a tick is let off the pace, and so is the end.
        #expect(thumb.on(.sectionOffset(-5), at: 0.11))
        #expect(thumb.on(.sectionOffset(0), at: 0.12, paced: false))
        #expect(thumb.on(.sectionOffset(100), at: 0.13, paced: false))
        // Trembling at zero's edge still taps once.
        #expect(!thumb.on(nil, at: 0.2))
        #expect(!thumb.on(.sectionOffset(0), at: 0.3, paced: false))
    }
}
