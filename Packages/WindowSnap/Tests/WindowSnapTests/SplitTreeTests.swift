import Foundation
import Testing
@testable import WindowSnap

@Suite struct SplitTreeTests {
    private func twoZones(_ axis: SplitAxis = .down, fraction: Double = 0.5) -> SplitTree {
        .split(Split(axis: axis, fraction: fraction, first: .zone, second: .zone))
    }

    @Test func fractionIsClampedToUnitRange() {
        #expect(Split(axis: .down, fraction: -0.3, first: .zone, second: .zone).fraction == 0)
        #expect(Split(axis: .down, fraction: 1.7, first: .zone, second: .zone).fraction == 1)
        #expect(Split(axis: .down, fraction: 0.25, first: .zone, second: .zone).fraction == 0.25)
    }

    @Test func nonFiniteFractionFallsBackToHalf() {
        #expect(Split(axis: .across, fraction: .nan, first: .zone, second: .zone).fraction == 0.5)
        #expect(Split(axis: .across, fraction: .infinity, first: .zone, second: .zone).fraction == 0.5)
    }

    @Test func singleZoneIsNoLayout() {
        #expect(SplitTree.zone.layout == nil)
    }

    @Test func treeWithASplitIsALayout() {
        let tree = twoZones()
        #expect(tree.layout == tree)
    }

    @Test func roundTripsThroughJSON() throws {
        let tree = SplitTree.split(Split(
            axis: .down, fraction: 0.25,
            first: .zone,
            second: .split(Split(axis: .across, fraction: 2.0 / 3.0, first: .zone, second: .zone))
        ))
        let data = try JSONEncoder().encode(tree)
        #expect(try JSONDecoder().decode(SplitTree.self, from: data) == tree)
    }

    @Test func roundTripsASingleZone() throws {
        let data = try JSONEncoder().encode(SplitTree.zone)
        #expect(try JSONDecoder().decode(SplitTree.self, from: data) == .zone)
    }

    @Test func decodingClampsAStoredFraction() throws {
        let json = #"{"type":"split","axis":"down","fraction":4,"first":{"type":"zone"},"second":{"type":"zone"}}"#
        let tree = try JSONDecoder().decode(SplitTree.self, from: Data(json.utf8))
        #expect(tree == twoZones(.down, fraction: 1))
    }

    @Test func decodingRejectsAnUnknownNodeType() {
        let json = #"{"type":"blob"}"#
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(SplitTree.self, from: Data(json.utf8))
        }
    }

    @Test func decodingRejectsAnUnknownAxis() {
        let json = #"{"type":"split","axis":"diagonal","fraction":0.5,"first":{"type":"zone"},"second":{"type":"zone"}}"#
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(SplitTree.self, from: Data(json.utf8))
        }
    }
}
