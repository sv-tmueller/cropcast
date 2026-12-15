import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

/// AppKit global space: origin at the bottom-left of the primary screen, y up.
/// AX/CG global space: origin at the top-left of the primary screen, y down.
@Suite struct GlobalSpaceTests {
    private let primaryHeight = 900.0

    // Primary 1440x900 at the origin, a 1920x1080 screen to its left (bottoms
    // aligned) and a 1440x900 screen above it, in AppKit coordinates.
    private let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
    private let above = CGRect(x: 0, y: 900, width: 1440, height: 900)

    @Test func flipsAPointOnThePrimaryScreen() {
        let flipped = GlobalSpace.flip(CGPoint(x: 100, y: 800), primaryHeight: primaryHeight)
        #expect(flipped == CGPoint(x: 100, y: 100))
    }

    @Test func flippingTwiceGivesTheOriginalPoint() {
        let point = CGPoint(x: -300.5, y: 1234.25)
        let back = GlobalSpace.flip(GlobalSpace.flip(point, primaryHeight: primaryHeight), primaryHeight: primaryHeight)
        #expect(back == point)
    }

    @Test func theFlippedPrimaryScreenKeepsItsPlace() {
        #expect(GlobalSpace.flip(primary, primaryHeight: primaryHeight) == primary)
    }

    @Test func aScreenLeftOfThePrimaryKeepsNegativeXAndMovesUpWhenTaller() {
        // Bottoms aligned, 180 pt taller than the primary: its top is 180 pt above the primary's.
        let flipped = GlobalSpace.flip(left, primaryHeight: primaryHeight)
        #expect(flipped == CGRect(x: -1920, y: -180, width: 1920, height: 1080))
    }

    @Test func aScreenAboveThePrimaryHasNegativeY() {
        let flipped = GlobalSpace.flip(above, primaryHeight: primaryHeight)
        #expect(flipped == CGRect(x: 0, y: -900, width: 1440, height: 900))
    }

    @Test func aPointerOnTheScreenAboveIsFoundThere() {
        // AppKit (700, 1500) is 600 pt above the primary's top edge.
        let pointer = GlobalSpace.flip(CGPoint(x: 700, y: 1500), primaryHeight: primaryHeight)
        #expect(pointer == CGPoint(x: 700, y: -600))
        let frames = [primary, left, above].map { GlobalSpace.flip($0, primaryHeight: primaryHeight) }
        #expect(GlobalSpace.screenIndex(containing: pointer, in: frames) == 2)
    }

    @Test func aPointerOnTheScreenLeftIsFoundThere() {
        let pointer = GlobalSpace.flip(CGPoint(x: -500, y: 1000), primaryHeight: primaryHeight)
        let frames = [primary, left, above].map { GlobalSpace.flip($0, primaryHeight: primaryHeight) }
        #expect(GlobalSpace.screenIndex(containing: pointer, in: frames) == 1)
    }

    @Test func aPointerOnASharedEdgeBelongsToOneScreenOnly() {
        // x = 0 is the primary's left edge and the left screen's right edge.
        let frames = [primary, left].map { GlobalSpace.flip($0, primaryHeight: primaryHeight) }
        #expect(GlobalSpace.screenIndex(containing: CGPoint(x: 0, y: 100), in: frames) == 0)
        #expect(GlobalSpace.screenIndex(containing: CGPoint(x: -0.5, y: 100), in: frames) == 1)
    }

    @Test func aPointerOutsideEveryScreenFindsNone() {
        let frames = [primary].map { GlobalSpace.flip($0, primaryHeight: primaryHeight) }
        #expect(GlobalSpace.screenIndex(containing: CGPoint(x: 5000, y: 5000), in: frames) == nil)
        #expect(GlobalSpace.screenIndex(containing: CGPoint(x: Double.nan, y: 0), in: frames) == nil)
    }

    @Test func aWindowBelongsToTheScreenItOverlapsMost() {
        let frames = [primary, left].map { GlobalSpace.flip($0, primaryHeight: primaryHeight) }
        // 300 pt on the left screen, 100 pt on the primary.
        let window = CGRect(x: -300, y: 200, width: 400, height: 300)
        #expect(GlobalSpace.screenIndex(forWindow: window, in: frames) == 1)
    }

    @Test func aWindowOnNoScreenFindsNone() {
        let frames = [primary].map { GlobalSpace.flip($0, primaryHeight: primaryHeight) }
        #expect(GlobalSpace.screenIndex(forWindow: CGRect(x: 4000, y: 4000, width: 10, height: 10), in: frames) == nil)
    }

    @Test func unusableRectsAreNotFlippedIntoNonsense() {
        #expect(GlobalSpace.flip(CGPoint(x: Double.nan, y: 1), primaryHeight: primaryHeight).x.isNaN)
        #expect(GlobalSpace.screenIndex(containing: CGPoint(x: 1, y: 1), in: [CGRect(x: 0, y: 0, width: -5, height: 10)]) == nil)
    }
}
