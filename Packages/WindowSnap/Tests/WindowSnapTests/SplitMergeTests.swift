import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct SplitMergeTests {
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)

    private func halves(_ axis: SplitAxis = .down, first: SplitTree = .zone, second: SplitTree = .zone) -> SplitTree {
        .split(Split(axis: axis, fraction: 0.5, first: first, second: second))
    }

    // MARK: node lookup

    @Test func nodeAtRootIsTheTree() {
        #expect(halves().node(at: .root) == halves())
    }

    @Test func nodeAtPathWalksFirstAndSecond() {
        let tree = halves(.down, first: .zone, second: halves(.across))
        #expect(tree.node(at: NodePath([.second])) == halves(.across))
        #expect(tree.node(at: NodePath([.second, .first])) == .zone)
        #expect(tree.node(at: NodePath([.first, .first])) == nil)
    }

    // MARK: split

    @Test func splittingTheRootZoneAcrossMakesTwoStackedZones() {
        let result = SplitTree.zone.splitting(at: .root, axis: .across, in: screen)
        #expect(result == halves(.across))
    }

    @Test func splittingDownMakesTwoSideBySideZones() {
        #expect(SplitTree.zone.splitting(at: .root, axis: .down, in: screen) == halves(.down))
    }

    @Test func splittingANestedZoneReplacesOnlyThatZone() {
        let tree = halves(.down)
        let result = tree.splitting(at: NodePath([.second]), axis: .across, in: screen)
        #expect(result == halves(.down, first: .zone, second: halves(.across)))
    }

    @Test func splittingASplitNodeIsRefused() {
        #expect(halves().splitting(at: .root, axis: .across, in: screen) == nil)
    }

    @Test func splittingAMissingPathIsRefused() {
        #expect(SplitTree.zone.splitting(at: NodePath([.first]), axis: .down, in: screen) == nil)
    }

    @Test func splittingIsAllowedAtExactlyTwiceTheFloor() {
        let bounds = CGRect(x: 0, y: 0, width: 400, height: 400)
        #expect(SplitTree.zone.splitting(at: .root, axis: .down, in: bounds) != nil)
        #expect(SplitTree.zone.splitting(at: .root, axis: .across, in: bounds) != nil)
    }

    @Test func splittingIsRefusedWhenAHalfWouldBeBelowTheFloor() {
        let narrow = CGRect(x: 0, y: 0, width: 399, height: 800)
        #expect(SplitTree.zone.splitting(at: .root, axis: .down, in: narrow) == nil)
        #expect(SplitTree.zone.splitting(at: .root, axis: .across, in: narrow) != nil)
        let short = CGRect(x: 0, y: 0, width: 800, height: 399)
        #expect(SplitTree.zone.splitting(at: .root, axis: .across, in: short) == nil)
    }

    @Test func splittingChecksTheNestedZoneNotTheScreen() {
        // The right zone is 500 wide x 800 tall; its half would be 250 wide: fine.
        // Its left sibling after a second split is 250: splitting that one again is refused.
        let tree = halves(.down, first: .zone, second: .zone)
        let quarter = tree.splitting(at: NodePath([.first]), axis: .down, in: screen)
        #expect(quarter != nil)
        let eighth = quarter?.splitting(at: NodePath([.first, .first]), axis: .down, in: screen)
        #expect(eighth == nil)
    }

    @Test func splittingWithUnusableBoundsIsRefused() {
        let nan = CGRect(x: 0, y: 0, width: Double.nan, height: 800)
        #expect(SplitTree.zone.splitting(at: .root, axis: .down, in: nan) == nil)
        #expect(SplitTree.zone.splitting(at: .root, axis: .across, in: .zero) == nil)
    }

    // MARK: merge

    @Test func mergingTheRootIsRefused() {
        #expect(halves().merging(at: .root) == nil)
        #expect(SplitTree.zone.merging(at: .root) == nil)
    }

    @Test func mergingAZoneAndItsSiblingBecomeOneZone() {
        let tree = halves(.down, first: .zone, second: halves(.across))
        // Merge the zone at [.second, .first]: its parent split (across) becomes one zone.
        let result = tree.merging(at: NodePath([.second, .first]))
        #expect(result == halves(.down, first: .zone, second: .zone))
    }

    @Test func mergingARootChildLeavesASingleZone() {
        let result = halves().merging(at: NodePath([.first]))
        #expect(result == .zone)
        #expect(result?.layout == nil)
    }

    @Test func mergingDropsASiblingThatIsItselfSplit() {
        let tree = halves(.down, first: .zone, second: halves(.across))
        #expect(tree.merging(at: NodePath([.first])) == .zone)
    }

    @Test func mergingAMissingPathIsRefused() {
        #expect(halves().merging(at: NodePath([.first, .second])) == nil)
    }
}
