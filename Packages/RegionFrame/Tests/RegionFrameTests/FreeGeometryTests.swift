import CoreGraphics
import Testing
@testable import RegionFrame

/// Free means whole-point width and height, each at least 360 pt, inside the display.
func expectValidFree(_ rect: CGRect, in display: CGRect, sourceLocation: SourceLocation = #_sourceLocation) {
    let whole = [rect.minX, rect.minY, rect.width, rect.height].allSatisfy { $0 == $0.rounded() }
    #expect(whole, "not whole points: \(rect)", sourceLocation: sourceLocation)
    #expect(rect.width >= 360 && rect.height >= 360, "below the 360 pt floor: \(rect)", sourceLocation: sourceLocation)
    #expect(display.contains(rect), "\(rect) escapes \(display)", sourceLocation: sourceLocation)
}

/// Start rect used by the free tests: 800x500 at local (300, 100). It fits every
/// test display with room for +100 wide and +40 tall on every side.
let freeStartLocal = CGRect(x: 300, y: 100, width: 800, height: 500)

@Suite struct FreeClampTests {
    @Test(arguments: TestDisplays.all)
    func oversizedRectShrinksToTheDisplay(display: CGRect) {
        let result = FrameGeometry.clamp(CGRect(x: display.minX, y: display.minY, width: 9000, height: 5000), to: display, shape: .free)
        #expect(result == display)
    }

    @Test(arguments: TestDisplays.all)
    func tinyRectGrowsToTheFloorOnEachSide(display: CGRect) {
        let result = FrameGeometry.clamp(place(CGRect(x: 10, y: 10, width: 100, height: 100), on: display), to: display, shape: .free)
        #expect(result.size == CGSize(width: 360, height: 360))
        expectValidFree(result, in: display)
        let wide = FrameGeometry.clamp(place(CGRect(x: 10, y: 10, width: 900, height: 100), on: display), to: display, shape: .free)
        #expect(wide.size == CGSize(width: 900, height: 360))
    }

    @Test func anyShapeIsKeptAndRoundedToWholePoints() {
        let result = FrameGeometry.clamp(CGRect(x: 10.4, y: 20.6, width: 800.4, height: 500.6), to: TestDisplays.main, shape: .free)
        #expect(result == CGRect(x: 10, y: 21, width: 800, height: 501))
    }

    @Test func rectHangingOffTheEdgeIsShiftedInside() {
        let result = FrameGeometry.clamp(CGRect(x: 1700, y: 1000, width: 1000, height: 500), to: TestDisplays.main, shape: .free)
        #expect(result == CGRect(x: 800, y: 669, width: 1000, height: 500))
    }

    @Test func rectBelowAndLeftOfTheDisplayIsShiftedInside() {
        let result = FrameGeometry.clamp(CGRect(x: -9000, y: -9000, width: 500, height: 400), to: TestDisplays.negative, shape: .free)
        #expect(result == CGRect(x: -2000, y: -1200, width: 500, height: 400))
    }

    @Test(arguments: TestDisplays.all + smallDisplays, hostileNumbers)
    func nonFiniteRectComponentsDoNotTrapAndStayInside(display: CGRect, value: CGFloat) {
        for rect in [
            CGRect(x: value, y: 0, width: 640, height: 360),
            CGRect(x: 0, y: value, width: 640, height: 360),
            CGRect(x: 0, y: 0, width: value, height: 360),
            CGRect(x: 0, y: 0, width: 640, height: value),
            CGRect(x: value, y: value, width: value, height: value),
        ] {
            let result = FrameGeometry.clamp(rect, to: display, shape: .free)
            #expect(display.contains(result), "\(result) escapes \(display)")
        }
    }

    @Test func nanWidthSnapsToTheFloor() {
        let result = FrameGeometry.clamp(CGRect(x: 100, y: 100, width: CGFloat.nan, height: 500), to: TestDisplays.main, shape: .free)
        #expect(result == CGRect(x: 100, y: 100, width: 360, height: 500))
    }
}

@Suite struct FreeMoveTests {
    @Test(arguments: TestDisplays.all)
    func moveShiftsByTheRoundedDelta(display: CGRect) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.move(start, by: CGVector(dx: 50.4, dy: -20.6), in: display, shape: .free)
        #expect(result == start.offsetBy(dx: 50, dy: -21))
        expectValidFree(result, in: display)
    }

    @Test(arguments: TestDisplays.all)
    func moveIsClampedAtAllFourEdges(display: CGRect) {
        let start = place(freeStartLocal, on: display)
        let left = FrameGeometry.move(start, by: CGVector(dx: -99999, dy: 0), in: display, shape: .free)
        let right = FrameGeometry.move(start, by: CGVector(dx: 99999, dy: 0), in: display, shape: .free)
        let down = FrameGeometry.move(start, by: CGVector(dx: 0, dy: -99999), in: display, shape: .free)
        let up = FrameGeometry.move(start, by: CGVector(dx: 0, dy: 99999), in: display, shape: .free)
        #expect(left == CGRect(x: display.minX, y: start.minY, width: 800, height: 500))
        #expect(right == CGRect(x: display.maxX - 800, y: start.minY, width: 800, height: 500))
        #expect(down == CGRect(x: start.minX, y: display.minY, width: 800, height: 500))
        #expect(up == CGRect(x: start.minX, y: display.maxY - 500, width: 800, height: 500))
    }

    @Test(arguments: TestDisplays.all)
    func moveNeverChangesTheShape(display: CGRect) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.move(start, by: CGVector(dx: 123, dy: 45), in: display, shape: .free)
        #expect(result.size == start.size)
    }
}

@Suite struct FreeCornerResizeTests {
    func expectFixedCorner(_ result: CGRect, of start: CGRect, handle: FrameHandle, sourceLocation: SourceLocation = #_sourceLocation) {
        let dir = direction(of: handle)
        if dir.x > 0 { #expect(result.minX == start.minX, sourceLocation: sourceLocation) } else { #expect(result.maxX == start.maxX, sourceLocation: sourceLocation) }
        if dir.y > 0 { #expect(result.minY == start.minY, sourceLocation: sourceLocation) } else { #expect(result.maxY == start.maxY, sourceLocation: sourceLocation) }
    }

    @Test(arguments: TestDisplays.all, cornerHandles)
    func widthAndHeightChangeIndependently(display: CGRect, handle: FrameHandle) {
        let start = place(freeStartLocal, on: display)
        let dir = direction(of: handle)

        let grown = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * 100, dy: dir.y * 40), in: display, shape: .free)
        #expect(grown.size == CGSize(width: 900, height: 540))
        expectFixedCorner(grown, of: start, handle: handle)
        expectValidFree(grown, in: display)

        let shrunk = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * -100, dy: dir.y * -40), in: display, shape: .free)
        #expect(shrunk.size == CGSize(width: 700, height: 460))
        expectFixedCorner(shrunk, of: start, handle: handle)
        expectValidFree(shrunk, in: display)

        let mixed = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * 100, dy: dir.y * -40), in: display, shape: .free)
        #expect(mixed.size == CGSize(width: 900, height: 460))
        expectFixedCorner(mixed, of: start, handle: handle)
    }

    @Test(arguments: TestDisplays.all, cornerHandles)
    func aPureHorizontalDragLeavesTheHeightAlone(display: CGRect, handle: FrameHandle) {
        let start = place(freeStartLocal, on: display)
        let dir = direction(of: handle)
        let result = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * 100, dy: 0), in: display, shape: .free)
        #expect(result.size == CGSize(width: 900, height: 500))
        expectFixedCorner(result, of: start, handle: handle)
    }

    @Test(arguments: TestDisplays.all, cornerHandles)
    func dragPastTheFloorStopsAt360x360(display: CGRect, handle: FrameHandle) {
        let start = place(freeStartLocal, on: display)
        let dir = direction(of: handle)
        let result = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * -5000, dy: dir.y * -5000), in: display, shape: .free)
        #expect(result.size == CGSize(width: 360, height: 360))
        expectFixedCorner(result, of: start, handle: handle)
        expectValidFree(result, in: display)
    }

    @Test(arguments: zip(TestDisplays.all, [CGSize(width: 1500, height: 1069), CGSize(width: 4820, height: 1340), CGSize(width: 1620, height: 980), CGSize(width: 1300, height: 800)]))
    func dragPastTheDisplayFillsTheRoomAroundTheFixedCorner(display: CGRect, expected: CGSize) {
        // Fixed corner is the start's bottom-left at local (300, 100).
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .topRight, by: CGVector(dx: 99999, dy: 99999), in: display, shape: .free)
        #expect(result == CGRect(origin: start.origin, size: expected))
    }

    @Test(arguments: TestDisplays.all, FrameHandle.allCases)
    func hostileDeltasStayInsideTheDisplay(display: CGRect, handle: FrameHandle) {
        let start = place(freeStartLocal, on: display)
        for value in hostileNumbers {
            for delta in [CGVector(dx: value, dy: value), CGVector(dx: value, dy: 0), CGVector(dx: 0, dy: value), CGVector(dx: value, dy: -value)] {
                expectValidFree(FrameGeometry.resize(start, handle: handle, by: delta, in: display, shape: .free), in: display)
            }
        }
    }

    @Test(arguments: TestDisplays.all, FrameHandle.allCases)
    func nanDeltaChangesNothing(display: CGRect, handle: FrameHandle) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: CGFloat.nan, dy: CGFloat.nan), in: display, shape: .free)
        #expect(result == start)
    }
}

@Suite struct FreeEdgeResizeTests {
    @Test(arguments: TestDisplays.all)
    func rightEdgeChangesOnlyTheWidth(display: CGRect) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .right, by: CGVector(dx: 100, dy: 777), in: display, shape: .free)
        #expect(result == CGRect(x: start.minX, y: start.minY, width: 900, height: 500)) // dy is ignored
    }

    @Test(arguments: TestDisplays.all)
    func leftEdgeChangesOnlyTheWidthAndKeepsTheRightEdge(display: CGRect) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .left, by: CGVector(dx: -100, dy: 777), in: display, shape: .free)
        #expect(result == CGRect(x: start.minX - 100, y: start.minY, width: 900, height: 500))
        #expect(result.maxX == start.maxX)
    }

    @Test(arguments: TestDisplays.all)
    func topEdgeChangesOnlyTheHeight(display: CGRect) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .top, by: CGVector(dx: 777, dy: 40), in: display, shape: .free)
        #expect(result == CGRect(x: start.minX, y: start.minY, width: 800, height: 540)) // dx is ignored
    }

    @Test(arguments: TestDisplays.all)
    func bottomEdgeChangesOnlyTheHeightAndKeepsTheTopEdge(display: CGRect) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .bottom, by: CGVector(dx: 777, dy: -40), in: display, shape: .free)
        #expect(result == CGRect(x: start.minX, y: start.minY - 40, width: 800, height: 540))
        #expect(result.maxY == start.maxY)
    }

    @Test(arguments: TestDisplays.all, edgeHandles)
    func dragPastTheFloorStopsAt360OnThatSideOnly(display: CGRect, handle: FrameHandle) {
        let start = place(freeStartLocal, on: display)
        let dir = direction(of: handle)
        let result = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * -5000, dy: dir.y * -5000), in: display, shape: .free)
        #expect(result.size == CGSize(width: dir.x != 0 ? 360 : 800, height: dir.y != 0 ? 360 : 500))
        expectValidFree(result, in: display)
    }

    @Test(arguments: zip(TestDisplays.all, [1500, 4820, 1620, 1300]))
    func rightEdgeDragFillsTheRoomToTheDisplayEdge(display: CGRect, expectedWidth: Int) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .right, by: CGVector(dx: 99999, dy: 0), in: display, shape: .free)
        #expect(result == CGRect(x: start.minX, y: start.minY, width: CGFloat(expectedWidth), height: 500))
        #expect(result.maxX == display.maxX)
    }

    @Test(arguments: zip(TestDisplays.all, [1069, 1340, 980, 800]))
    func topEdgeDragFillsTheRoomToTheDisplayEdge(display: CGRect, expectedHeight: Int) {
        let start = place(freeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .top, by: CGVector(dx: 0, dy: 99999), in: display, shape: .free)
        #expect(result == CGRect(x: start.minX, y: start.minY, width: 800, height: CGFloat(expectedHeight)))
        #expect(result.maxY == display.maxY)
    }
}

@Suite struct FreePresetTests {
    @Test func withoutACurrentFrameThePresetKeepsSixteenNineAtFullHeight() {
        let display = TestDisplays.right
        #expect(FrameGeometry.preset(.left, in: display, shape: .free) == display)
        #expect(FrameGeometry.preset(.center, in: display, shape: .free) == display)
        #expect(FrameGeometry.preset(.right, in: display, shape: .free) == display)
    }

    @Test func presetsKeepTheCurrentRatioAtFullHeight() {
        // Current 800x600 is 4:3: on the ultrawide the full height 1440 gives 1920.
        let display = TestDisplays.ultrawide
        let current = CGRect(x: 0, y: 0, width: 800, height: 600)
        #expect(FrameGeometry.preset(.left, in: display, shape: .free, current: current) == CGRect(x: -1652, y: 1169, width: 1920, height: 1440))
        #expect(FrameGeometry.preset(.center, in: display, shape: .free, current: current) == CGRect(x: -52, y: 1169, width: 1920, height: 1440))
        #expect(FrameGeometry.preset(.right, in: display, shape: .free, current: current) == CGRect(x: 1548, y: 1169, width: 1920, height: 1440))
    }

    @Test func aFrameTooWideForTheDisplayIsScaledDownKeepingItsRatio() {
        // Current 1600x800 is 2:1: full height 1169 would need 2338 pt, so the width is the display's 1800 and the height 900.
        let display = TestDisplays.main
        let current = CGRect(x: 0, y: 0, width: 1600, height: 800)
        for preset in RegionPreset.allCases {
            #expect(FrameGeometry.preset(preset, in: display, shape: .free, current: current) == CGRect(x: 0, y: 134, width: 1800, height: 900))
        }
    }

    @Test(arguments: TestDisplays.all, RegionPreset.allCases)
    func presetsAreValid(display: CGRect, preset: RegionPreset) {
        for current in [nil, CGRect(x: 0, y: 0, width: 800, height: 600), CGRect(x: 0, y: 0, width: 2000, height: 400), CGRect(x: 0, y: 0, width: 400, height: 2000)] {
            expectValidFree(FrameGeometry.preset(preset, in: display, shape: .free, current: current), in: display)
        }
    }

    @Test(arguments: [CGFloat.nan, 0, .infinity])
    func anUnusableCurrentFrameFallsBackToSixteenNine(value: CGFloat) {
        let display = TestDisplays.right
        let current = CGRect(x: 0, y: 0, width: value, height: 300)
        #expect(FrameGeometry.preset(.center, in: display, shape: .free, current: current).size.height == 1080)
    }

    @Test func currentFrameIsIgnoredByFixedShapes() {
        let display = TestDisplays.right
        let current = CGRect(x: 0, y: 0, width: 400, height: 900)
        #expect(FrameGeometry.preset(.center, in: display, shape: .fourThree, current: current) == FrameGeometry.preset(.center, in: display, shape: .fourThree))
    }
}

@Suite struct FreeRestoreTests {
    @Test(arguments: TestDisplays.all)
    func nothingStoredFallsBackToTheCentrePreset(display: CGRect) {
        #expect(FrameGeometry.restore(local: nil, in: display, shape: .free) == FrameGeometry.preset(.center, in: display, shape: .free))
    }

    @Test func storedRectOfAnyShapeIsKept() {
        let stored = CGRect(x: 100, y: 50, width: 1000, height: 500)
        #expect(FrameGeometry.restore(local: stored, in: TestDisplays.right, shape: .free) == CGRect(x: 1900, y: 50, width: 1000, height: 500))
        #expect(FrameGeometry.restore(local: stored, in: TestDisplays.negative, shape: .free) == CGRect(x: -1900, y: -1150, width: 1000, height: 500))
    }

    @Test func oversizedStoredRectIsClampedToTheDisplay() {
        let result = FrameGeometry.restore(local: CGRect(x: 0, y: 0, width: 9000, height: 5000), in: TestDisplays.main, shape: .free)
        #expect(result == TestDisplays.main)
    }

    @Test func tinyStoredRectGrowsToTheFloor() {
        let result = FrameGeometry.restore(local: CGRect(x: 10, y: 10, width: 100, height: 100), in: TestDisplays.main, shape: .free)
        #expect(result == CGRect(x: 10, y: 10, width: 360, height: 360))
    }

    @Test func storedRectThatMissesTheDisplayFallsBackToTheCentrePreset() {
        let stored = CGRect(x: 5000, y: 5000, width: 640, height: 360)
        #expect(FrameGeometry.restore(local: stored, in: TestDisplays.main, shape: .free) == FrameGeometry.preset(.center, in: TestDisplays.main, shape: .free))
    }
}

@Suite struct FreeShapeSwitchTests {
    @Test func switchingToFreeKeepsAValidRectAsIs() {
        let sixteen = CGRect(x: 100, y: 100, width: 1280, height: 720)
        #expect(FrameGeometry.refit(sixteen, to: .free, in: TestDisplays.main) == sixteen)
        let four = CGRect(x: 260, y: 100, width: 960, height: 720)
        #expect(FrameGeometry.refit(four, to: .free, in: TestDisplays.main) == four)
    }

    @Test func switchingToFreeLiftsATinyRectToTheFloorOnTheOldCentre() {
        // 100x100 at (500, 300): centre (550, 350) -> 360x360 at (370, 170).
        let result = FrameGeometry.refit(CGRect(x: 500, y: 300, width: 100, height: 100), to: .free, in: TestDisplays.main)
        #expect(result == CGRect(x: 370, y: 170, width: 360, height: 360))
    }

    @Test func freeToSixteenNineKeepsCentreAndHeightOnTheStep() {
        // 1000x700 at (50, 60): centre (550, 410); height 700 -> k = round(700/9) = 78 -> 1248x702 at x = -74, shifted inside.
        let result = FrameGeometry.refit(CGRect(x: 50, y: 60, width: 1000, height: 700), to: .sixteenNine, in: TestDisplays.main)
        #expect(result == CGRect(x: 0, y: 59, width: 1248, height: 702))
        expectValid(result, in: TestDisplays.main)
    }

    @Test func freeToFourThreeKeepsCentreAndHeight() {
        // 1000x600 at (300, 200): centre (800, 500); height 600 -> k = 200 -> 800x600 at (400, 200).
        let result = FrameGeometry.refit(CGRect(x: 300, y: 200, width: 1000, height: 600), to: .fourThree, in: TestDisplays.main)
        #expect(result == CGRect(x: 400, y: 200, width: 800, height: 600))
    }

    @Test func switchingNeverLeavesTheDisplayForHostileRects() {
        for display in TestDisplays.all + smallDisplays {
            for value in hostileNumbers {
                for shape in RegionShape.allCases {
                    let rect = CGRect(x: value, y: 0, width: value, height: 360)
                    let result = FrameGeometry.refit(rect, to: shape, in: display)
                    #expect(display.contains(result), "\(result) escapes \(display)")
                }
            }
        }
    }
}
