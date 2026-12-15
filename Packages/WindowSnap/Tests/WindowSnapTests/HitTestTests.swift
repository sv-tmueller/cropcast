import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct HitTestTests {
    private let frame = CGRect(x: 0, y: 0, width: 1000, height: 800)

    private var leftRightTopBottom: [Zone] {
        // Left | (top over bottom)
        SplitTree.split(Split(
            axis: .down, fraction: 0.5,
            first: .zone,
            second: .split(Split(axis: .across, fraction: 0.5, first: .zone, second: .zone))
        )).zones(frame: frame, visibleFrame: frame)
    }

    @Test func findsTheZoneUnderThePoint() {
        let zones = leftRightTopBottom
        #expect(Zone.hit(at: CGPoint(x: 100, y: 700), in: zones)?.path == NodePath([.first]))
        #expect(Zone.hit(at: CGPoint(x: 900, y: 100), in: zones)?.path == NodePath([.second, .first]))
        #expect(Zone.hit(at: CGPoint(x: 900, y: 700), in: zones)?.path == NodePath([.second, .second]))
    }

    @Test func aPointOnALineBelongsToTheZoneAfterIt() {
        let zones = leftRightTopBottom
        // On the vertical line x = 500: the right-hand zones.
        #expect(Zone.hit(at: CGPoint(x: 500, y: 100), in: zones)?.path == NodePath([.second, .first]))
        // On the horizontal line y = 400, right half: the bottom zone.
        #expect(Zone.hit(at: CGPoint(x: 900, y: 400), in: zones)?.path == NodePath([.second, .second]))
        // On the crossing of both lines.
        #expect(Zone.hit(at: CGPoint(x: 500, y: 400), in: zones)?.path == NodePath([.second, .second]))
    }

    @Test func aPointOnTheTopLeftEdgeIsInside() {
        #expect(Zone.hit(at: CGPoint(x: 0, y: 0), in: leftRightTopBottom)?.path == NodePath([.first]))
    }

    @Test func aPointOnTheFarEdgesIsOutside() {
        let zones = leftRightTopBottom
        #expect(Zone.hit(at: CGPoint(x: 1000, y: 100), in: zones) == nil)
        #expect(Zone.hit(at: CGPoint(x: 100, y: 800), in: zones) == nil)
    }

    @Test func aPointOutsideTheScreenHitsNothing() {
        let zones = leftRightTopBottom
        #expect(Zone.hit(at: CGPoint(x: -1, y: 100), in: zones) == nil)
        #expect(Zone.hit(at: CGPoint(x: 100, y: -1), in: zones) == nil)
        #expect(Zone.hit(at: CGPoint(x: 5000, y: 5000), in: zones) == nil)
    }

    @Test func aPointInTheMenuBarHitsNothing() {
        let visible = CGRect(x: 0, y: 25, width: 1000, height: 775)
        let zones = SplitTree.zone.zones(frame: frame, visibleFrame: visible)
        #expect(Zone.hit(at: CGPoint(x: 500, y: 10), in: zones) == nil)
        #expect(Zone.hit(at: CGPoint(x: 500, y: 25), in: zones)?.path == .root)
    }

    @Test func aNonFinitePointHitsNothing() {
        let zones = leftRightTopBottom
        #expect(Zone.hit(at: CGPoint(x: Double.nan, y: 100), in: zones) == nil)
        #expect(Zone.hit(at: CGPoint(x: 100, y: Double.infinity), in: zones) == nil)
    }

    @Test func noZonesHitNothing() {
        #expect(Zone.hit(at: CGPoint(x: 1, y: 1), in: []) == nil)
    }
}
