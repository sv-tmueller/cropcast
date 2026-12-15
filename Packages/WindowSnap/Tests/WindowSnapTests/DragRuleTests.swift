import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct DragRuleTests {
    private let start = CGPoint(x: 100, y: 200)
    private let moved = CGPoint(x: 140, y: 230)
    private let size = CGSize(width: 800, height: 600)

    /// A rule with the key held and the mouse down on a window at `start`.
    private func pressed(keyHeld: Bool = true) -> SnapDragRule {
        var rule = SnapDragRule()
        rule.keyChanged(held: keyHeld)
        rule.mouseDown(windowPosition: start, windowSize: size)
        return rule
    }

    @Test func startsIdleWithNoZones() {
        let rule = SnapDragRule()
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        #expect(!rule.needsWindowPosition)
    }

    @Test func aMouseDownAloneIsNotADrag() {
        let rule = pressed()
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        #expect(rule.needsWindowPosition)
    }

    @Test func zonesShowOnceTheWindowMovedWithTheKeyHeld() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(rule.isDragging)
        #expect(rule.showsZones)
        #expect(!rule.needsWindowPosition)
    }

    @Test func aDragWithoutTheKeyNeverShowsZones() {
        var rule = pressed(keyHeld: false)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(rule.isDragging)
        #expect(!rule.showsZones)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aKeyPressWithNoWindowMoveNeverShowsZones() {
        // Shift held while selecting text: the mouse is down and dragging, but
        // the window under it stays where it was.
        var rule = pressed(keyHeld: false)
        rule.keyChanged(held: true)
        rule.mouseDragged(windowPosition: start, windowSize: size)
        rule.mouseDragged(windowPosition: start, windowSize: size)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aDragThatReadsNoPositionIsNotADrag() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: nil, windowSize: size)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
    }

    @Test func pressingTheKeyDuringADragShowsZones() {
        var rule = pressed(keyHeld: false)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        rule.keyChanged(held: true)
        #expect(rule.showsZones)
        let snapped = rule.mouseUp()
        #expect(snapped)
    }

    @Test func releasingTheKeyHidesTheZones() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        rule.keyChanged(held: false)
        #expect(!rule.showsZones)
    }

    @Test func aKeyReleasedBeforeTheDropDoesNotSnap() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        rule.keyChanged(held: false)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aKeyPressedAgainBeforeTheDropSnaps() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        rule.keyChanged(held: false)
        rule.keyChanged(held: true)
        let snapped = rule.mouseUp()
        #expect(snapped)
    }

    @Test func dropSnapsWhenZonesWereShown() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        let snapped = rule.mouseUp()
        #expect(snapped)
    }

    @Test func aDragStaysADragWhenTheWindowComesBackToItsStart() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        rule.mouseDragged(windowPosition: start, windowSize: size)
        #expect(rule.isDragging)
        #expect(rule.showsZones)
    }

    @Test func mouseUpEndsTheGesture() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        _ = rule.mouseUp()
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        // The key state survives; the next gesture starts clean.
        rule.mouseDown(windowPosition: start, windowSize: size)
        #expect(!rule.isDragging)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aMouseDownOnNoSnappableWindowTracksNothing() {
        var rule = SnapDragRule()
        rule.keyChanged(held: true)
        rule.mouseDown(windowPosition: nil, windowSize: size)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        #expect(!rule.needsWindowPosition)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aNewMouseDownDiscardsTheGestureInProgress() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        rule.mouseDown(windowPosition: nil, windowSize: size)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
    }

    @Test func eventsWithoutAMouseDownAreIgnored() {
        var rule = SnapDragRule()
        rule.keyChanged(held: true)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(!rule.isDragging)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func nonFinitePositionsNeverCountAsMoves() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: CGPoint(x: Double.nan, y: 0), windowSize: size)
        #expect(!rule.isDragging)
    }

    // MARK: - Resizes are not drags

    private let smaller = CGSize(width: 760, height: 570)

    @Test func aResizeFromTheTopLeftEdgeIsNotADrag() {
        // Position and size both change: the window was resized, not moved.
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: smaller)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aResizeFromTheBottomRightEdgeIsNotADrag() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: start, windowSize: smaller)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
    }

    @Test func onceAResizeWasSeenThePressNeverBecomesADrag() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: start, windowSize: smaller)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aSizeChangeAfterTheDragStartedEndsItAsNoDrag() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(rule.showsZones)
        rule.mouseDragged(windowPosition: moved, windowSize: smaller)
        #expect(!rule.isDragging)
        #expect(!rule.showsZones)
        let snapped = rule.mouseUp()
        #expect(!snapped)
    }

    @Test func aDragKeepsAskingForTheSizeSoAResizeCanEndIt() {
        var rule = pressed()
        #expect(rule.needsWindowSize)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(rule.needsWindowSize)
        _ = rule.mouseUp()
        #expect(!rule.needsWindowSize)
    }

    @Test func anUnreadableSizeDoesNotStartADragUntilItIsReadAndUnchanged() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: nil)
        #expect(!rule.isDragging)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(rule.isDragging)
    }

    @Test func anUnreadableSizeDuringADragChangesNothing() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        rule.mouseDragged(windowPosition: moved, windowSize: nil)
        #expect(rule.isDragging)
        #expect(rule.showsZones)
    }

    @Test func aMouseDownWithoutAReadableSizeTracksNothing() {
        var rule = SnapDragRule()
        rule.keyChanged(held: true)
        rule.mouseDown(windowPosition: start, windowSize: nil)
        rule.mouseDragged(windowPosition: moved, windowSize: size)
        #expect(!rule.isDragging)
        #expect(!rule.needsWindowPosition)
        #expect(!rule.needsWindowSize)
    }

    @Test func aNonFiniteSizeCountsAsUnreadable() {
        var rule = pressed()
        rule.mouseDragged(windowPosition: moved, windowSize: CGSize(width: Double.nan, height: 600))
        #expect(!rule.isDragging)
    }
}
