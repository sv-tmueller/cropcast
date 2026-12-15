import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

/// Where the editor puts the zone bar (y grows downward, like the canvas).
@Suite struct ZoneBarPlacementTests {
    private let bar = CGSize(width: 300, height: 30)
    /// Toolbar of a 1000 pt wide screen: centred, 12 pt down, 44 pt tall.
    private let toolbar = CGRect(x: 350, y: 12, width: 300, height: 44)

    @Test func withoutAToolbarTheBarSitsAtTheMockupPosition() {
        let zone = CGRect(x: 100, y: 200, width: 600, height: 400)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: bar, toolbar: nil) == CGPoint(x: 124, y: 238))
    }

    @Test func aZoneLeftOfTheToolbarKeepsTheMockupPosition() {
        // Left half of Halves: the bar spans x 24...324, the toolbar starts at 350.
        let zone = CGRect(x: 0, y: 0, width: 500, height: 800)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: bar, toolbar: toolbar) == CGPoint(x: 24, y: 38))
    }

    @Test func aZoneBelowTheToolbarKeepsTheMockupPosition() {
        let zone = CGRect(x: 500, y: 100, width: 500, height: 700)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: bar, toolbar: toolbar) == CGPoint(x: 524, y: 138))
    }

    @Test func aBarTouchingTheToolbarOnlyAtAnEdgeIsNotMoved() {
        // The bar's top edge (y 56) is the toolbar's bottom edge: no overlap.
        let zone = CGRect(x: 500, y: 18, width: 500, height: 700)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: bar, toolbar: toolbar) == CGPoint(x: 524, y: 56))
    }

    @Test func aBarUnderTheToolbarMovesBelowItWithAGap() {
        // Right half of Halves at the top of the screen: the default bar
        // (x 524...824, y 38...68) meets the toolbar (x 350...650, y 12...56).
        let zone = CGRect(x: 500, y: 0, width: 500, height: 800)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: bar, toolbar: toolbar) == CGPoint(x: 524, y: 64))
    }

    @Test func theMiddleOfThirdsMovesBelowTheToolbarToo() {
        let zone = CGRect(x: 333, y: 0, width: 334, height: 800)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: CGSize(width: 220, height: 30), toolbar: toolbar)
            == CGPoint(x: 357, y: 64))
    }

    @Test func theMovedBarStaysInsideAZoneThatIsBigEnough() {
        let zone = CGRect(x: 500, y: 0, width: 500, height: 94)
        let origin = ZoneBarPlacement.origin(zone: zone, barSize: bar, toolbar: toolbar)
        #expect(origin.y == 64)
        #expect(origin.y + bar.height <= zone.maxY)
    }

    @Test func aZoneTooShortForTheMovedBarStillPutsItBelowTheToolbar() {
        // Below the toolbar (y 64...94) would leave the zone (bottom 80), but
        // staying under the toolbar would hide the bar, so it leaves the zone.
        let zone = CGRect(x: 500, y: 0, width: 500, height: 80)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: bar, toolbar: toolbar) == CGPoint(x: 524, y: 64))
    }

    @Test func aSmallZoneStillKeepsTheBarInsideIt() {
        let zone = CGRect(x: 0, y: 0, width: 100, height: 60)
        #expect(ZoneBarPlacement.origin(zone: zone, barSize: CGSize(width: 80, height: 30), toolbar: nil) == CGPoint(x: 20, y: 30))
    }
}
