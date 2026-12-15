import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct SnappedFrameTests {
    private let zone = CGRect(x: 100, y: 50, width: 500, height: 800)

    @Test func insetsTheZoneByFourPointsOnEachSide() {
        let frame = SnapFrame.frame(in: zone)
        #expect(frame == CGRect(x: 104, y: 54, width: 492, height: 792))
    }

    @Test func neighbouringWindowsAreEightPointsApart() {
        let left = SnapFrame.frame(in: CGRect(x: 0, y: 0, width: 500, height: 800))
        let right = SnapFrame.frame(in: CGRect(x: 500, y: 0, width: 500, height: 800))
        let leftEdge = (left?.origin.x ?? 0) + (left?.size.width ?? 0)
        #expect((right?.origin.x ?? 0) - leftEdge == 8)
    }

    @Test func aSizeTheAppAcceptedAsAskedChangesNothing() {
        let frame = SnapFrame.frame(in: zone, acceptedSize: CGSize(width: 492, height: 792))
        #expect(frame == CGRect(x: 104, y: 54, width: 492, height: 792))
    }

    @Test func aSmallerAcceptedSizeStillFillsTheInsetZone() {
        let frame = SnapFrame.frame(in: zone, acceptedSize: CGSize(width: 300, height: 400))
        #expect(frame == CGRect(x: 104, y: 54, width: 492, height: 792))
    }

    @Test func aLargerAcceptedSizeKeepsItsSizeAnchoredAtTheTopLeft() {
        let frame = SnapFrame.frame(in: zone, acceptedSize: CGSize(width: 700, height: 900))
        #expect(frame == CGRect(x: 104, y: 54, width: 700, height: 900))
    }

    @Test func eachDimensionIsDecidedOnItsOwn() {
        let wider = SnapFrame.frame(in: zone, acceptedSize: CGSize(width: 700, height: 400))
        #expect(wider == CGRect(x: 104, y: 54, width: 700, height: 792))
        let taller = SnapFrame.frame(in: zone, acceptedSize: CGSize(width: 400, height: 900))
        #expect(taller == CGRect(x: 104, y: 54, width: 492, height: 900))
    }

    @Test func aNonsensicalAcceptedSizeIsIgnored() {
        for size in [CGSize(width: Double.nan, height: 10), CGSize(width: -5, height: 1000), CGSize(width: Double.infinity, height: 1)] {
            #expect(SnapFrame.frame(in: zone, acceptedSize: size) == CGRect(x: 104, y: 54, width: 492, height: 792))
        }
    }

    @Test func aTinyZoneKeepsTheFrameInsideIt() {
        let frame = SnapFrame.frame(in: CGRect(x: 0, y: 0, width: 6, height: 100))
        #expect(frame == CGRect(x: 1.5, y: 4, width: 3, height: 92))
    }

    @Test func anUnusableZoneHasNoFrame() {
        #expect(SnapFrame.frame(in: .zero) == nil)
        #expect(SnapFrame.frame(in: CGRect(x: 0, y: 0, width: Double.nan, height: 10)) == nil)
    }
}
