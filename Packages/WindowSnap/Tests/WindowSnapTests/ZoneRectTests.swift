import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct ZoneRectTests {
    private let frame = CGRect(x: 0, y: 0, width: 1000, height: 800)

    private func split(_ axis: SplitAxis, _ fraction: Double, _ first: SplitTree = .zone, _ second: SplitTree = .zone) -> SplitTree {
        .split(Split(axis: axis, fraction: fraction, first: first, second: second))
    }

    private func rects(_ zones: [Zone]) -> [CGRect] {
        zones.map(\.rect)
    }

    // MARK: rects from the frame

    @Test func aSingleZoneFillsTheFrame() {
        let zones = SplitTree.zone.zones(frame: frame, visibleFrame: frame)
        #expect(zones == [Zone(path: .root, rect: frame)])
    }

    @Test func aVerticalLineMakesLeftAndRight() {
        let zones = split(.down, 0.25).zones(frame: frame, visibleFrame: frame)
        #expect(zones.map(\.path) == [NodePath([.first]), NodePath([.second])])
        #expect(rects(zones) == [
            CGRect(x: 0, y: 0, width: 250, height: 800),
            CGRect(x: 250, y: 0, width: 750, height: 800),
        ])
    }

    @Test func aHorizontalLineMakesTopAndBottom() {
        let zones = split(.across, 0.25).zones(frame: frame, visibleFrame: frame)
        #expect(rects(zones) == [
            CGRect(x: 0, y: 0, width: 1000, height: 200),
            CGRect(x: 0, y: 200, width: 1000, height: 600),
        ])
    }

    @Test func aLineMayStopAtAnotherLine() {
        // Left | (top over bottom): the horizontal line stops at the vertical one.
        let zones = split(.down, 0.5, .zone, split(.across, 0.5)).zones(frame: frame, visibleFrame: frame)
        #expect(rects(zones) == [
            CGRect(x: 0, y: 0, width: 500, height: 800),
            CGRect(x: 500, y: 0, width: 500, height: 400),
            CGRect(x: 500, y: 400, width: 500, height: 400),
        ])
    }

    @Test func rectsFollowTheFramesOrigin() {
        let offset = CGRect(x: -1920, y: 100, width: 1920, height: 1080)
        let zones = split(.down, 0.5).zones(frame: offset, visibleFrame: offset)
        #expect(rects(zones) == [
            CGRect(x: -1920, y: 100, width: 960, height: 1080),
            CGRect(x: -960, y: 100, width: 960, height: 1080),
        ])
    }

    @Test func neighbouringZonesShareTheirEdgeExactly() {
        let odd = CGRect(x: 0, y: 0, width: 1001, height: 777)
        let zones = split(.down, 1.0 / 3.0, .zone, split(.down, 2.0 / 7.0)).zones(frame: odd, visibleFrame: odd)
        let edges = zones.map { ($0.rect.origin.x, $0.rect.origin.x + $0.rect.size.width) }
        #expect(edges[0].1 == edges[1].0)
        #expect(edges[1].1 == edges[2].0)
        #expect(edges[2].1 == 1001)
    }

    @Test func anUnusableFrameHasNoZones() {
        let unusable = [
            CGRect.zero,
            CGRect(x: 0, y: 0, width: Double.nan, height: 10),
            CGRect(x: 0, y: 0, width: -10, height: 10),
            CGRect(x: Double.infinity, y: 0, width: 10, height: 10),
        ]
        for frame in unusable {
            #expect(SplitTree.zone.zones(frame: frame, visibleFrame: frame).isEmpty)
        }
    }

    // MARK: stop at the visible frame

    @Test func zonesStopAtTheMenuBarAndTheDock() {
        // y-down: a 25 pt menu bar on top, a 75 pt Dock at the bottom.
        let visible = CGRect(x: 0, y: 25, width: 1000, height: 700)
        let zones = split(.down, 0.5).zones(frame: frame, visibleFrame: visible)
        #expect(rects(zones) == [
            CGRect(x: 0, y: 25, width: 500, height: 700),
            CGRect(x: 500, y: 25, width: 500, height: 700),
        ])
    }

    @Test func zonesStopAtASideDock() {
        let visible = CGRect(x: 80, y: 0, width: 920, height: 800)
        let zones = split(.down, 0.5).zones(frame: frame, visibleFrame: visible)
        #expect(rects(zones) == [
            CGRect(x: 80, y: 0, width: 420, height: 800),
            CGRect(x: 500, y: 0, width: 500, height: 800),
        ])
    }

    @Test func aZoneFullyUnderTheDockIsDropped() {
        let visible = CGRect(x: 600, y: 0, width: 400, height: 800)
        let zones = split(.down, 0.5).zones(frame: frame, visibleFrame: visible)
        #expect(zones.map(\.path) == [NodePath([.second])])
        #expect(rects(zones) == [CGRect(x: 600, y: 0, width: 400, height: 800)])
    }

    @Test func aZoneThatOnlyTouchesTheVisibleFrameIsDropped() {
        let visible = CGRect(x: 500, y: 0, width: 500, height: 800)
        let zones = split(.down, 0.5).zones(frame: frame, visibleFrame: visible)
        #expect(zones.map(\.path) == [NodePath([.second])])
    }

    @Test func anUnusableVisibleFrameHasNoZones() {
        #expect(SplitTree.zone.zones(frame: frame, visibleFrame: .zero).isEmpty)
        #expect(SplitTree.zone.zones(frame: frame, visibleFrame: CGRect(x: 0, y: 0, width: 10, height: Double.nan)).isEmpty)
    }

    @Test func aVisibleFrameOutsideTheFrameHasNoZones() {
        let visible = CGRect(x: 2000, y: 0, width: 100, height: 100)
        #expect(SplitTree.zone.zones(frame: frame, visibleFrame: visible).isEmpty)
    }
}
