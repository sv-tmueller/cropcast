import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct MoveLineTests {
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)

    private func split(_ axis: SplitAxis, _ fraction: Double, _ first: SplitTree = .zone, _ second: SplitTree = .zone) -> SplitTree {
        .split(Split(axis: axis, fraction: fraction, first: first, second: second))
    }

    private func fraction(of tree: SplitTree?, at path: NodePath = .root) -> Double? {
        guard case .split(let split)? = tree?.node(at: path) else { return nil }
        return split.fraction
    }

    // MARK: plain moves

    @Test func movesTheLineToTheRequestedFraction() {
        let result = split(.down, 0.5).movingLine(at: .root, to: 0.6, in: screen)
        #expect(result == split(.down, 0.6))
    }

    @Test func leavesTheChildrenAlone() {
        let tree = split(.down, 0.5, .zone, split(.across, 0.3))
        let result = tree.movingLine(at: .root, to: 0.6, in: screen)
        #expect(result == split(.down, 0.6, .zone, split(.across, 0.3)))
    }

    @Test func movesANestedLine() {
        let tree = split(.down, 0.5, .zone, split(.across, 0.5))
        let result = tree.movingLine(at: NodePath([.second]), to: 0.7, in: screen)
        #expect(result == split(.down, 0.5, .zone, split(.across, 0.7)))
    }

    // MARK: detents

    @Test func snapsToHalfWithinEightPoints() {
        // 1000 pt wide: 8 pt is 0.008, so 7.5 pt snaps.
        let tree = split(.down, 0.3)
        #expect(fraction(of: tree.movingLine(at: .root, to: 0.5 + 0.0075, in: screen)) == 0.5)
        #expect(fraction(of: tree.movingLine(at: .root, to: 0.5 - 0.0075, in: screen)) == 0.5)
    }

    @Test func doesNotSnapToHalfBeyondEightPoints() {
        let tree = split(.down, 0.3)
        #expect(fraction(of: tree.movingLine(at: .root, to: 0.509, in: screen)) == 0.509)
    }

    @Test func snapsToAThirdAndTwoThirds() {
        let wide = CGRect(x: 0, y: 0, width: 900, height: 800)
        let tree = split(.down, 0.5)
        #expect(fraction(of: tree.movingLine(at: .root, to: 1.0 / 3.0 + 7.0 / 900.0, in: wide)) == 1.0 / 3.0)
        #expect(fraction(of: tree.movingLine(at: .root, to: 2.0 / 3.0 - 7.0 / 900.0, in: wide)) == 2.0 / 3.0)
        #expect(fraction(of: tree.movingLine(at: .root, to: 1.0 / 3.0 + 9.0 / 900.0, in: wide)) == 1.0 / 3.0 + 9.0 / 900.0)
    }

    private static let widths = [900.0, 1000.0, 1200.0, 1920.0]
    private static let detentFractions = [1.0 / 3.0, 1.0 / 2.0, 2.0 / 3.0]

    @Test func snapsAtExactlyEightPointsFromEveryDetent() {
        for width in Self.widths {
            for detent in Self.detentFractions {
                for offset in [-8.0, 8.0] {
                    let bounds = CGRect(x: 0, y: 0, width: width, height: 800)
                    let pointer = (detent * width + offset) / width
                    let result = split(.down, 0.4).movingLine(at: .root, to: pointer, in: bounds)
                    #expect(fraction(of: result) == detent, "width \(width), detent \(detent), offset \(offset)")
                }
            }
        }
    }

    @Test func doesNotSnapJustBeyondEightPointsFromAnyDetent() {
        for width in Self.widths {
            for detent in Self.detentFractions {
                for offset in [-8.5, 8.5] {
                    let bounds = CGRect(x: 0, y: 0, width: width, height: 800)
                    let pointer = (detent * width + offset) / width
                    let result = split(.down, 0.4).movingLine(at: .root, to: pointer, in: bounds)
                    #expect(fraction(of: result) == pointer, "width \(width), detent \(detent), offset \(offset)")
                }
            }
        }
    }

    @Test func detentDistanceIsMeasuredInTheSplitsOwnExtent() {
        // The nested split is 500 pt wide, so 6 pt is 0.012 of it: snaps.
        // On the 1000 pt screen the same fraction would be 12 pt: no snap.
        let tree = split(.down, 0.5, .zone, split(.down, 0.4))
        let nested = tree.movingLine(at: NodePath([.second]), to: 0.512, in: screen)
        #expect(fraction(of: nested, at: NodePath([.second])) == 0.5)
    }

    @Test func detentsWorkOnTheHorizontalAxisToo() {
        let tall = CGRect(x: 0, y: 0, width: 1000, height: 900)
        let result = split(.across, 0.2).movingLine(at: .root, to: 1.0 / 3.0 + 0.005, in: tall)
        #expect(fraction(of: result) == 1.0 / 3.0)
    }

    // MARK: floor

    @Test func stopsAtTheFloorOnTheFirstSide() {
        let result = split(.down, 0.5).movingLine(at: .root, to: 0.05, in: screen)
        #expect(fraction(of: result) == 0.2)
    }

    @Test func stopsAtTheFloorOnTheSecondSide() {
        let result = split(.down, 0.5).movingLine(at: .root, to: 0.97, in: screen)
        #expect(fraction(of: result) == 0.8)
    }

    @Test func floorUsesTheHeightForAHorizontalLine() {
        let result = split(.across, 0.5).movingLine(at: .root, to: 0.01, in: screen)
        #expect(fraction(of: result) == 0.25)
    }

    @Test func floorProtectsZonesBehindNestedLinesOnTheSameAxis() {
        // The first side holds two side-by-side zones, each half of it: it needs 400 pt.
        let tree = split(.down, 0.5, split(.down, 0.5), .zone)
        #expect(fraction(of: tree.movingLine(at: .root, to: 0.1, in: screen)) == 0.4)
    }

    @Test func floorScalesWithTheNestedFraction() {
        // The second side holds a quarter and three quarters: the quarter needs 200, so the side needs 800.
        let tree = split(.down, 0.5, .zone, split(.down, 0.25))
        let wide = CGRect(x: 0, y: 0, width: 2000, height: 800)
        #expect(fraction(of: tree.movingLine(at: .root, to: 0.95, in: wide)) == 0.6)
    }

    @Test func nestedLinesOnTheOtherAxisOnlyNeedTheirOwnFloor() {
        let tree = split(.down, 0.5, split(.across, 0.5), .zone)
        #expect(fraction(of: tree.movingLine(at: .root, to: 0.1, in: screen)) == 0.2)
    }

    @Test func floorBeatsADetent() {
        // The first side needs 400 of 1000 pt; the third at 333 is below it.
        let tree = split(.down, 0.5, split(.down, 0.5), .zone)
        #expect(fraction(of: tree.movingLine(at: .root, to: 1.0 / 3.0, in: screen)) == 0.4)
    }

    // MARK: refusals

    @Test func refusesWhenBothSidesCannotFitTheFloor() {
        let narrow = CGRect(x: 0, y: 0, width: 399, height: 800)
        #expect(split(.down, 0.5).movingLine(at: .root, to: 0.5, in: narrow) == nil)
    }

    @Test func refusesAZone() {
        #expect(SplitTree.zone.movingLine(at: .root, to: 0.5, in: screen) == nil)
    }

    @Test func refusesAPathOutsideTheTree() {
        #expect(split(.down, 0.5).movingLine(at: NodePath([.first]), to: 0.5, in: screen) == nil)
    }

    @Test func refusesUnusableBoundsOrFraction() {
        let tree = split(.down, 0.5)
        #expect(tree.movingLine(at: .root, to: 0.5, in: CGRect(x: 0, y: 0, width: Double.nan, height: 800)) == nil)
        #expect(tree.movingLine(at: .root, to: .nan, in: screen) == nil)
    }
}
