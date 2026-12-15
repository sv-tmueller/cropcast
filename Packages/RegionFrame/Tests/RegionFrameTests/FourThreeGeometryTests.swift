import CoreGraphics
import Testing
@testable import RegionFrame

/// 4:3 means `width = 4k`, `height = 3k` with `k` a whole number of points,
/// minimum 640x480 (`k = 160`).
func expectValidFourThree(_ rect: CGRect, in display: CGRect, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(rect.width * 3 == rect.height * 4, "not exactly 4:3: \(rect)", sourceLocation: sourceLocation)
    #expect(rect.width.truncatingRemainder(dividingBy: 4) == 0, "width not 4k: \(rect)", sourceLocation: sourceLocation)
    #expect(rect.minX == rect.minX.rounded() && rect.minY == rect.minY.rounded(), "origin not whole: \(rect)", sourceLocation: sourceLocation)
    #expect(display.contains(rect), "\(rect) escapes \(display)", sourceLocation: sourceLocation)
}

/// Start rect used by the 4:3 resize and move tests: k = 200 (800x600) at local
/// (300, 100). It fits every test display (the shortest is 900 pt tall) with room
/// for k = 220 on every side.
let fourThreeStartLocal = CGRect(x: 300, y: 100, width: 800, height: 600)

@Suite struct FourThreeBoundsTests {
    @Test func maxKIsLimitedByTheTighterAxis() {
        #expect(FrameGeometry.maxK(in: TestDisplays.main, ratio: .fourThree) == 389)      // height: 1169/3
        #expect(FrameGeometry.maxK(in: TestDisplays.ultrawide, ratio: .fourThree) == 480) // height: 1440/3
        #expect(FrameGeometry.maxK(in: TestDisplays.right, ratio: .fourThree) == 360)     // height: 1080/3
        #expect(FrameGeometry.maxK(in: TestDisplays.negative, ratio: .fourThree) == 300)  // height: 900/3
    }

    @Test func minimumFrameIs640x480() {
        #expect(FrameRatio.fourThree.minK == 160)
        #expect(FrameRatio.sixteenNine.minK == FrameGeometry.minK)
    }

    @Test func shapeKnowsItsRatio() {
        #expect(RegionShape.sixteenNine.ratio == .sixteenNine)
        #expect(RegionShape.fourThree.ratio == .fourThree)
        #expect(RegionShape.free.ratio == nil)
    }

    @Test func defaultShapeIsSixteenNineAndRawValuesAreStable() {
        #expect(RegionShape.allCases == [.sixteenNine, .fourThree, .free])
        #expect(RegionShape.allCases.map(\.rawValue) == ["16:9", "4:3", "free"])
        #expect(RegionShape(rawValue: "4:3") == .fourThree)
        #expect(RegionShape(rawValue: "nonsense") == nil)
    }
}

@Suite struct FourThreeClampTests {
    @Test(arguments: zip(TestDisplays.all, [389, 480, 360, 300]))
    func oversizedRectShrinksToLargestFit(display: CGRect, expectedK: Int) {
        let result = FrameGeometry.clamp(CGRect(x: display.minX, y: display.minY, width: 9000, height: 5000), to: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 4 * CGFloat(expectedK), height: 3 * CGFloat(expectedK)))
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: TestDisplays.all)
    func tinyRectGrowsToTheFloor(display: CGRect) {
        let result = FrameGeometry.clamp(place(CGRect(x: 10, y: 10, width: 100, height: 75), on: display), to: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 640, height: 480))
        expectValidFourThree(result, in: display)
    }

    @Test func nonFourThreeSizeSnapsToWidthSteps() {
        let display = TestDisplays.main
        let result = FrameGeometry.clamp(CGRect(x: 10, y: 10, width: 1001, height: 700), to: display, shape: .fourThree)
        #expect(result == CGRect(x: 10, y: 10, width: 1000, height: 750)) // k = round(1001/4) = 250
        expectValidFourThree(result, in: display)
    }

    @Test func rectHangingOffTheEdgeIsShiftedInside() {
        let result = FrameGeometry.clamp(CGRect(x: 1700, y: 1000, width: 1280, height: 960), to: TestDisplays.main, shape: .fourThree)
        #expect(result == CGRect(x: 520, y: 209, width: 1280, height: 960))
    }

    @Test func rectBelowAndLeftOfTheDisplayIsShiftedInside() {
        let result = FrameGeometry.clamp(CGRect(x: -9000, y: -9000, width: 640, height: 480), to: TestDisplays.negative, shape: .fourThree)
        #expect(result == CGRect(x: -2000, y: -1200, width: 640, height: 480))
    }

    @Test(arguments: TestDisplays.all + smallDisplays, hostileNumbers)
    func nonFiniteRectComponentsKeepTheInvariants(display: CGRect, value: CGFloat) {
        for rect in [
            CGRect(x: value, y: 0, width: 640, height: 480),
            CGRect(x: 0, y: value, width: 640, height: 480),
            CGRect(x: 0, y: 0, width: value, height: 480),
            CGRect(x: value, y: value, width: value, height: value),
        ] {
            expectValidFourThree(FrameGeometry.clamp(rect, to: display, shape: .fourThree), in: display)
        }
    }
}

@Suite struct FourThreeMoveTests {
    @Test(arguments: TestDisplays.all)
    func moveShiftsByTheRoundedDelta(display: CGRect) {
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.move(start, by: CGVector(dx: 50.4, dy: -20.6), in: display, shape: .fourThree)
        #expect(result == start.offsetBy(dx: 50, dy: -21))
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: TestDisplays.all)
    func moveIsClampedAtAllFourEdges(display: CGRect) {
        let start = place(fourThreeStartLocal, on: display)
        let left = FrameGeometry.move(start, by: CGVector(dx: -99999, dy: 0), in: display, shape: .fourThree)
        let right = FrameGeometry.move(start, by: CGVector(dx: 99999, dy: 0), in: display, shape: .fourThree)
        let down = FrameGeometry.move(start, by: CGVector(dx: 0, dy: -99999), in: display, shape: .fourThree)
        let up = FrameGeometry.move(start, by: CGVector(dx: 0, dy: 99999), in: display, shape: .fourThree)
        #expect(left == CGRect(x: display.minX, y: start.minY, width: 800, height: 600))
        #expect(right == CGRect(x: display.maxX - 800, y: start.minY, width: 800, height: 600))
        #expect(down == CGRect(x: start.minX, y: display.minY, width: 800, height: 600))
        #expect(up == CGRect(x: start.minX, y: display.maxY - 600, width: 800, height: 600))
        for result in [left, right, down, up] { expectValidFourThree(result, in: display) }
    }

    @Test(arguments: TestDisplays.all, hostileNumbers)
    func hostileDeltasKeepTheInvariants(display: CGRect, value: CGFloat) {
        let start = place(fourThreeStartLocal, on: display)
        for delta in [CGVector(dx: value, dy: value), CGVector(dx: value, dy: 0), CGVector(dx: -value, dy: value)] {
            expectValidFourThree(FrameGeometry.move(start, by: delta, in: display, shape: .fourThree), in: display)
        }
    }
}

@Suite struct FourThreeCornerResizeTests {
    func expectFixedCorner(_ result: CGRect, of start: CGRect, handle: FrameHandle, sourceLocation: SourceLocation = #_sourceLocation) {
        let dir = direction(of: handle)
        if dir.x > 0 { #expect(result.minX == start.minX, sourceLocation: sourceLocation) } else { #expect(result.maxX == start.maxX, sourceLocation: sourceLocation) }
        if dir.y > 0 { #expect(result.minY == start.minY, sourceLocation: sourceLocation) } else { #expect(result.maxY == start.maxY, sourceLocation: sourceLocation) }
    }

    @Test(arguments: TestDisplays.all, cornerHandles)
    func horizontalDragGrowsAndShrinks(display: CGRect, handle: FrameHandle) {
        let start = place(fourThreeStartLocal, on: display)
        let dir = direction(of: handle)

        let grown = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * 80, dy: 0), in: display, shape: .fourThree)
        #expect(grown.size == CGSize(width: 880, height: 660)) // k = 220
        expectFixedCorner(grown, of: start, handle: handle)
        expectValidFourThree(grown, in: display)

        let shrunk = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * -80, dy: 0), in: display, shape: .fourThree)
        #expect(shrunk.size == CGSize(width: 720, height: 540)) // k = 180
        expectFixedCorner(shrunk, of: start, handle: handle)
        expectValidFourThree(shrunk, in: display)
    }

    @Test(arguments: TestDisplays.all, cornerHandles)
    func verticalDragGrowsAndShrinks(display: CGRect, handle: FrameHandle) {
        let start = place(fourThreeStartLocal, on: display)
        let dir = direction(of: handle)

        let grown = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: 0, dy: dir.y * 60), in: display, shape: .fourThree)
        #expect(grown.size == CGSize(width: 880, height: 660))
        expectFixedCorner(grown, of: start, handle: handle)
        expectValidFourThree(grown, in: display)

        let shrunk = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: 0, dy: dir.y * -60), in: display, shape: .fourThree)
        #expect(shrunk.size == CGSize(width: 720, height: 540))
        expectFixedCorner(shrunk, of: start, handle: handle)
        expectValidFourThree(shrunk, in: display)
    }

    @Test(arguments: TestDisplays.all, cornerHandles)
    func diagonalDragFollowsTheDominantAxis(display: CGRect, handle: FrameHandle) {
        let start = place(fourThreeStartLocal, on: display)
        let dir = direction(of: handle)

        // Width wins: |dx|*3 = 240 >= |dy|*4 = 40.
        let widthWins = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * 80, dy: dir.y * 10), in: display, shape: .fourThree)
        #expect(widthWins.size == CGSize(width: 880, height: 660))
        expectFixedCorner(widthWins, of: start, handle: handle)
        expectValidFourThree(widthWins, in: display)

        // Height wins: |dx|*3 = 24 < |dy|*4 = 240.
        let heightWins = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * 8, dy: dir.y * 60), in: display, shape: .fourThree)
        #expect(heightWins.size == CGSize(width: 880, height: 660))
        expectFixedCorner(heightWins, of: start, handle: handle)
        expectValidFourThree(heightWins, in: display)
    }

    @Test(arguments: TestDisplays.all, FrameHandle.allCases)
    func dragPastTheFloorStopsAt640x480(display: CGRect, handle: FrameHandle) {
        let start = place(fourThreeStartLocal, on: display)
        let dir = direction(of: handle)
        let result = FrameGeometry.resize(start, handle: handle, by: CGVector(dx: dir.x * -5000, dy: dir.y * -5000), in: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 640, height: 480))
        expectValidFourThree(result, in: display)
        if cornerHandles.contains(handle) { expectFixedCorner(result, of: start, handle: handle) }
    }

    @Test(arguments: zip(TestDisplays.all, [356, 446, 326, 266]))
    func dragPastTheDisplayStopsAtTheRoomAroundTheFixedCorner(display: CGRect, expectedK: Int) {
        // Fixed corner is the start's bottom-left at local (300, 100); the height is the tighter axis.
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .topRight, by: CGVector(dx: 99999, dy: 99999), in: display, shape: .fourThree)
        #expect(result.width == CGFloat(4 * expectedK))
        #expect(result.origin == start.origin)
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: TestDisplays.all, FrameHandle.allCases)
    func hostileDeltasKeepTheInvariants(display: CGRect, handle: FrameHandle) {
        let start = place(fourThreeStartLocal, on: display)
        for value in hostileNumbers {
            for delta in [CGVector(dx: value, dy: value), CGVector(dx: value, dy: 0), CGVector(dx: 0, dy: value), CGVector(dx: value, dy: -value)] {
                expectValidFourThree(FrameGeometry.resize(start, handle: handle, by: delta, in: display, shape: .fourThree), in: display)
            }
        }
    }
}

@Suite struct FourThreeEdgeResizeTests {
    @Test(arguments: TestDisplays.all)
    func rightEdgeKeepsLeftEdgeAndCentresVertically(display: CGRect) {
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .right, by: CGVector(dx: 80, dy: 777), in: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 880, height: 660)) // dy is ignored
        #expect(result.minX == start.minX)
        #expect(result.midY == start.midY)
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: TestDisplays.all)
    func leftEdgeKeepsRightEdgeAndCentresVertically(display: CGRect) {
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .left, by: CGVector(dx: -80, dy: 777), in: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 880, height: 660))
        #expect(result.maxX == start.maxX)
        #expect(result.midY == start.midY)
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: TestDisplays.all)
    func topEdgeKeepsBottomEdgeAndCentresHorizontally(display: CGRect) {
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .top, by: CGVector(dx: 777, dy: 60), in: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 880, height: 660)) // dx is ignored
        #expect(result.minY == start.minY)
        #expect(result.midX == start.midX)
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: TestDisplays.all)
    func bottomEdgeKeepsTopEdgeAndCentresHorizontally(display: CGRect) {
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .bottom, by: CGVector(dx: 777, dy: -60), in: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 880, height: 660))
        #expect(result.maxY == start.maxY)
        #expect(result.midX == start.midX)
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: TestDisplays.all)
    func otherAxisIsShiftedBackInsideAtTheBottom(display: CGRect) {
        // Centring the taller frame would push it 30 pt below the display.
        let start = place(CGRect(x: 300, y: 0, width: 800, height: 600), on: display)
        let result = FrameGeometry.resize(start, handle: .right, by: CGVector(dx: 80, dy: 0), in: display, shape: .fourThree)
        #expect(result.size == CGSize(width: 880, height: 660))
        #expect(result.minY == display.minY)
        #expect(result.minX == start.minX)
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: zip(TestDisplays.all, [375, 480, 360, 300]))
    func rightEdgeDragStopsAtTheRoomOrTheDisplayHeight(display: CGRect, expectedK: Int) {
        // Room right of local x=300 limits k on the main display; the display height limits it on the others.
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .right, by: CGVector(dx: 99999, dy: 0), in: display, shape: .fourThree)
        #expect(result.width == CGFloat(4 * expectedK))
        #expect(result.minX == start.minX)
        expectValidFourThree(result, in: display)
    }

    @Test(arguments: zip(TestDisplays.all, [356, 446, 326, 266]))
    func topEdgeDragStopsAtTheRoomAboveTheBottomEdge(display: CGRect, expectedK: Int) {
        let start = place(fourThreeStartLocal, on: display)
        let result = FrameGeometry.resize(start, handle: .top, by: CGVector(dx: 0, dy: 99999), in: display, shape: .fourThree)
        #expect(result.height == CGFloat(3 * expectedK))
        #expect(result.minY == start.minY)
        expectValidFourThree(result, in: display)
    }
}

@Suite struct FourThreePresetTests {
    @Test func mainDisplayGivesTheLargestFrameCentredVerticallyRoundedDown() {
        let display = TestDisplays.main // k = 389: 1556x1167
        #expect(FrameGeometry.preset(.left, in: display, shape: .fourThree) == CGRect(x: 0, y: 1, width: 1556, height: 1167))
        #expect(FrameGeometry.preset(.center, in: display, shape: .fourThree) == CGRect(x: 122, y: 1, width: 1556, height: 1167))
        #expect(FrameGeometry.preset(.right, in: display, shape: .fourThree) == CGRect(x: 244, y: 1, width: 1556, height: 1167))
    }

    @Test func ultrawideSlotsAreFullHeight() {
        let display = TestDisplays.ultrawide // 1920x1440
        #expect(FrameGeometry.preset(.left, in: display, shape: .fourThree) == CGRect(x: -1652, y: 1169, width: 1920, height: 1440))
        #expect(FrameGeometry.preset(.center, in: display, shape: .fourThree) == CGRect(x: -52, y: 1169, width: 1920, height: 1440))
        #expect(FrameGeometry.preset(.right, in: display, shape: .fourThree) == CGRect(x: 1548, y: 1169, width: 1920, height: 1440))
    }

    @Test func sixteenNineDisplaysGiveAFullHeightSlot() {
        #expect(FrameGeometry.preset(.left, in: TestDisplays.right, shape: .fourThree) == CGRect(x: 1800, y: 0, width: 1440, height: 1080))
        #expect(FrameGeometry.preset(.center, in: TestDisplays.right, shape: .fourThree) == CGRect(x: 2040, y: 0, width: 1440, height: 1080))
        #expect(FrameGeometry.preset(.right, in: TestDisplays.right, shape: .fourThree) == CGRect(x: 2280, y: 0, width: 1440, height: 1080))
        #expect(FrameGeometry.preset(.left, in: TestDisplays.negative, shape: .fourThree) == CGRect(x: -2000, y: -1200, width: 1200, height: 900))
        #expect(FrameGeometry.preset(.center, in: TestDisplays.negative, shape: .fourThree) == CGRect(x: -1800, y: -1200, width: 1200, height: 900))
        #expect(FrameGeometry.preset(.right, in: TestDisplays.negative, shape: .fourThree) == CGRect(x: -1600, y: -1200, width: 1200, height: 900))
    }

    @Test(arguments: TestDisplays.all, RegionPreset.allCases)
    func presetsAreValid(display: CGRect, preset: RegionPreset) {
        expectValidFourThree(FrameGeometry.preset(preset, in: display, shape: .fourThree), in: display)
    }
}

@Suite struct FourThreeRestoreTests {
    @Test(arguments: TestDisplays.all)
    func nothingStoredFallsBackToTheCentrePreset(display: CGRect) {
        #expect(FrameGeometry.restore(local: nil, in: display, shape: .fourThree) == FrameGeometry.preset(.center, in: display, shape: .fourThree))
    }

    @Test func storedFourThreeRectFollowsAMovedDisplayOrigin() {
        let stored = CGRect(x: 100, y: 50, width: 960, height: 720)
        #expect(FrameGeometry.restore(local: stored, in: TestDisplays.right, shape: .fourThree) == CGRect(x: 1900, y: 50, width: 960, height: 720))
        #expect(FrameGeometry.restore(local: stored, in: TestDisplays.negative, shape: .fourThree) == CGRect(x: -1900, y: -1150, width: 960, height: 720))
    }

    @Test func oversizedStoredRectIsClamped() {
        let result = FrameGeometry.restore(local: CGRect(x: 0, y: 0, width: 9000, height: 5000), in: TestDisplays.main, shape: .fourThree)
        #expect(result == CGRect(x: 0, y: 0, width: 1556, height: 1167))
    }

    @Test func storedSixteenNineRectIsRefittedKeepingCentreAndHeight() {
        // Global (1900, 50, 1280, 720): centre (2540, 410), height 720 -> 960x720.
        let stored = CGRect(x: 100, y: 50, width: 1280, height: 720)
        let result = FrameGeometry.restore(local: stored, in: TestDisplays.right, shape: .fourThree)
        #expect(result == CGRect(x: 2060, y: 50, width: 960, height: 720))
    }

    @Test func storedFourThreeRectIsRefittedToSixteenNine() {
        // Global (1900, 50, 960, 720): centre (2380, 410) -> 1280x720 at x = 1740, shifted inside to 1800.
        let stored = CGRect(x: 100, y: 50, width: 960, height: 720)
        let result = FrameGeometry.restore(local: stored, in: TestDisplays.right, shape: .sixteenNine)
        #expect(result == CGRect(x: 1800, y: 50, width: 1280, height: 720))
    }
}

@Suite struct FourThreeShapeSwitchTests {
    @Test func sixteenNineToFourThreeKeepsCentreAndHeight() {
        // Centre (740, 460), height 720 -> 960x720.
        let result = FrameGeometry.refit(CGRect(x: 100, y: 100, width: 1280, height: 720), to: .fourThree, in: TestDisplays.main)
        #expect(result == CGRect(x: 260, y: 100, width: 960, height: 720))
    }

    @Test func fourThreeToSixteenNineKeepsCentreAndHeight() {
        let result = FrameGeometry.refit(CGRect(x: 260, y: 100, width: 960, height: 720), to: .sixteenNine, in: TestDisplays.main)
        #expect(result == CGRect(x: 100, y: 100, width: 1280, height: 720))
    }

    @Test func tooWideAFrameShrinksToTheLargestFitOnTheOldCentre() {
        // 1440x1080 at (100, 20): centre (820, 560), height 1080 -> k = 120, limited to 112 -> 1792x1008.
        // Centred: x = floor(820 - 896) = -76, shifted inside to 0; y = floor(560 - 504) = 56.
        let result = FrameGeometry.refit(CGRect(x: 100, y: 20, width: 1440, height: 1080), to: .sixteenNine, in: TestDisplays.main)
        #expect(result == CGRect(x: 0, y: 56, width: 1792, height: 1008))
    }

    @Test func fourThreeFloorKeepsTheOldCentre() {
        // Free 400x400 at (500, 300): centre (700, 500); k = round(400/3) = 133 is lifted to 160 -> 640x480.
        // Centred: x = 700 - 320 = 380, y = 500 - 240 = 260.
        let result = FrameGeometry.refit(CGRect(x: 500, y: 300, width: 400, height: 400), to: .fourThree, in: TestDisplays.main)
        #expect(result == CGRect(x: 380, y: 260, width: 640, height: 480))
    }

    @Test func sixteenNineFloorKeepsTheOldCentre() {
        // 640x360 at (100, 100) is 16:9 at the floor; 4:3 lifts it to 640x480 on the same centre (420, 280).
        let four = FrameGeometry.refit(CGRect(x: 100, y: 100, width: 640, height: 360), to: .fourThree, in: TestDisplays.main)
        // k = round(360/3) = 120 -> 160 (floor): 640x480, x = 420 - 320 = 100, y = floor(280 - 240) = 40.
        #expect(four == CGRect(x: 100, y: 40, width: 640, height: 480))
    }

    @Test func switchingToTheSameShapeChangesNothing() {
        let rect = CGRect(x: 100, y: 100, width: 1280, height: 720)
        #expect(FrameGeometry.refit(rect, to: .sixteenNine, in: TestDisplays.main) == rect)
        let four = CGRect(x: 260, y: 100, width: 960, height: 720)
        #expect(FrameGeometry.refit(four, to: .fourThree, in: TestDisplays.main) == four)
    }

    @Test(arguments: RegionShape.allCases, RegionShape.allCases)
    func everySwitchKeepsTheTargetShapeValid(from: RegionShape, to: RegionShape) {
        for display in TestDisplays.all {
            let start = FrameGeometry.clamp(place(CGRect(x: 300, y: 100, width: 800, height: 600), on: display), to: display, shape: from)
            let result = FrameGeometry.refit(start, to: to, in: display)
            switch to {
            case .sixteenNine: expectValid(result, in: display)
            case .fourThree: expectValidFourThree(result, in: display)
            case .free: expectValidFree(result, in: display)
            }
        }
    }
}
