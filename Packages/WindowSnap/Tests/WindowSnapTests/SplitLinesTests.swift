import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct SplitLinesTests {
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)

    private func split(_ axis: SplitAxis, _ fraction: Double = 0.5, first: SplitTree = .zone, second: SplitTree = .zone) -> SplitTree {
        .split(Split(axis: axis, fraction: fraction, first: first, second: second))
    }

    @Test func aSingleZoneHasNoLines() {
        #expect(SplitTree.zone.lines(frame: screen, visibleFrame: screen).isEmpty)
    }

    @Test func aVerticalLineRunsTheFullHeightAtItsFraction() {
        let lines = split(.down, 0.25).lines(frame: screen, visibleFrame: screen)
        #expect(lines == [SplitLine(path: .root, axis: .down, start: CGPoint(x: 250, y: 0), end: CGPoint(x: 250, y: 800))])
    }

    @Test func aHorizontalLineRunsTheFullWidthAtItsFraction() {
        let lines = split(.across).lines(frame: screen, visibleFrame: screen)
        #expect(lines == [SplitLine(path: .root, axis: .across, start: CGPoint(x: 0, y: 400), end: CGPoint(x: 1000, y: 400))])
    }

    @Test func aLineIsPlacedInTheFrameNotAtTheOrigin() {
        let frame = CGRect(x: -1000, y: 100, width: 1000, height: 800)
        let lines = split(.down).lines(frame: frame, visibleFrame: frame)
        #expect(lines.first?.start == CGPoint(x: -500, y: 100))
        #expect(lines.first?.end == CGPoint(x: -500, y: 900))
    }

    @Test func aLineStopsAtTheLineItMeetsAndCarriesItsSplitsPath() {
        let tree = split(.down, first: .zone, second: split(.across, 0.25))
        let lines = tree.lines(frame: screen, visibleFrame: screen)
        #expect(lines.map(\.path) == [.root, NodePath([.second])])
        #expect(lines.map(\.axis) == [.down, .across])
        #expect(lines[1].start == CGPoint(x: 500, y: 200))
        #expect(lines[1].end == CGPoint(x: 1000, y: 200))
    }

    @Test func linesComeInPreOrder() {
        let tree = split(.down, first: split(.across), second: split(.across))
        let paths = tree.lines(frame: screen, visibleFrame: screen).map(\.path)
        #expect(paths == [.root, NodePath([.first]), NodePath([.second])])
    }

    @Test func aLineIsCutToTheVisibleFrame() {
        let visible = CGRect(x: 0, y: 25, width: 1000, height: 700)
        let line = split(.down).lines(frame: screen, visibleFrame: visible).first
        #expect(line?.start == CGPoint(x: 500, y: 25))
        #expect(line?.end == CGPoint(x: 500, y: 725))
    }

    @Test func aLineOutsideTheVisibleFrameIsLeftOut() {
        let visible = CGRect(x: 600, y: 0, width: 400, height: 800)
        #expect(split(.down).lines(frame: screen, visibleFrame: visible).isEmpty)
    }

    @Test func aLineOnTheVisibleEdgeSeparatesNoZonesAndIsLeftOut() {
        let visible = CGRect(x: 500, y: 0, width: 500, height: 800)
        #expect(split(.down).lines(frame: screen, visibleFrame: visible).isEmpty)
    }

    @Test func aLineWhoseSegmentIsOutsideTheVisibleFrameIsLeftOut() {
        // The across line only spans x 500...1000; the visible frame ends at 400.
        let tree = split(.down, first: .zone, second: split(.across))
        let visible = CGRect(x: 0, y: 0, width: 400, height: 800)
        #expect(tree.lines(frame: screen, visibleFrame: visible).isEmpty)
    }

    @Test func theMidpointIsTheMiddleOfTheVisibleSegment() {
        let visible = CGRect(x: 0, y: 25, width: 1000, height: 775)
        let line = split(.down).lines(frame: screen, visibleFrame: visible).first
        #expect(line?.midpoint == CGPoint(x: 500, y: 412.5))
    }

    @Test func unusableFramesGiveNoLines() {
        let tree = split(.down)
        #expect(tree.lines(frame: .zero, visibleFrame: screen).isEmpty)
        #expect(tree.lines(frame: screen, visibleFrame: CGRect(x: 0, y: 0, width: -5, height: 10)).isEmpty)
        #expect(tree.lines(frame: CGRect(x: 0, y: 0, width: Double.nan, height: 10), visibleFrame: screen).isEmpty)
    }

    @Test func everyLineSeparatesTwoDifferentZonesAtItsMidpoint() {
        let visible = CGRect(x: 0, y: 25, width: 1000, height: 775)
        for template in SnapTemplate.allCases {
            let tree = template.tree
            let zones = tree.zones(frame: screen, visibleFrame: visible)
            for line in tree.lines(frame: screen, visibleFrame: visible) {
                let mid = line.midpoint
                let before = line.axis == .down ? CGPoint(x: mid.x - 1, y: mid.y) : CGPoint(x: mid.x, y: mid.y - 1)
                let a = Zone.hit(at: before, in: zones)
                let b = Zone.hit(at: mid, in: zones)
                #expect(a != nil && b != nil && a?.path != b?.path)
            }
        }
    }

    @Test func aNestedTreeHasOneLinePerSplit() {
        let tree = split(.down, 1.0 / 3.0, first: split(.across), second: split(.across, 0.5, first: .zone, second: split(.down)))
        #expect(tree.lines(frame: screen, visibleFrame: screen).count == 4)
    }
}
