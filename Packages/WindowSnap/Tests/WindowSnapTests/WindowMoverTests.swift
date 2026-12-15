import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

/// A window that records what it is asked and behaves like an app with a minimum size.
private final class FakeWindow: SnapWindow {
    enum Call: Equatable {
        case setPosition(CGPoint)
        case setSize(CGSize)
        case readSize
    }

    var calls: [Call] = []
    var position = CGPoint(x: 900, y: 900)
    var size = CGSize(width: 300, height: 300)
    var minimumSize = CGSize.zero
    /// An app that clamps a growing window against its old position: when the
    /// size is forced up by the minimum, the window ends up shifted.
    var shiftWhenClamped = CGPoint.zero
    var readableSize = true
    /// A window the app does not let the user (or us) resize.
    var resizable = true

    func setPosition(_ point: CGPoint) {
        calls.append(.setPosition(point))
        position = point
    }

    func setSize(_ new: CGSize) {
        calls.append(.setSize(new))
        guard resizable else { return }
        let clamped = CGSize(width: max(new.width, minimumSize.width), height: max(new.height, minimumSize.height))
        if clamped != new {
            position = CGPoint(x: position.x + shiftWhenClamped.x, y: position.y + shiftWhenClamped.y)
        }
        size = clamped
    }

    func readSize() -> CGSize? {
        calls.append(.readSize)
        return readableSize ? size : nil
    }
}

@Suite struct WindowMoverTests {
    private let zone = CGRect(x: 1000, y: 25, width: 500, height: 775)
    private let inset = CGRect(x: 1004, y: 29, width: 492, height: 767)

    @Test func appliesPositionThenSizeThenPositionAndReadsTheSizeBack() {
        let window = FakeWindow()
        _ = WindowMover.snap(window, to: zone)
        #expect(window.calls == [
            .setPosition(inset.origin),
            .setSize(inset.size),
            .setPosition(inset.origin),
            .readSize,
        ])
    }

    @Test func returnsTheInsetZoneWhenTheAppTookTheSize() {
        let window = FakeWindow()
        #expect(WindowMover.snap(window, to: zone) == inset)
        #expect(window.position == inset.origin)
        #expect(window.size == inset.size)
    }

    @Test func anAppThatWillNotShrinkSitsAtTheZonesTopLeftWithItsMinimumSize() {
        let window = FakeWindow()
        window.minimumSize = CGSize(width: 600, height: 400)
        window.shiftWhenClamped = CGPoint(x: -50, y: 20)
        let frame = WindowMover.snap(window, to: zone)
        #expect(frame == CGRect(x: 1004, y: 29, width: 600, height: 767))
        #expect(window.position == CGPoint(x: 1004, y: 29))
        #expect(window.size == CGSize(width: 600, height: 767))
        // The re-anchor is a fourth write, after the read back.
        #expect(window.calls.suffix(2) == [.readSize, .setPosition(inset.origin)])
    }

    @Test func aWindowThatTookTheRequestedSizeIsNotMovedAgainAfterTheReadBack() {
        let window = FakeWindow()
        _ = WindowMover.snap(window, to: zone)
        #expect(window.calls.last == .readSize)
    }

    @Test func aWindowThatCannotBeResizedKeepsItsSizeAtTheZonesTopLeftInset() {
        let window = FakeWindow()
        window.resizable = false
        window.size = CGSize(width: 600, height: 900)
        let frame = WindowMover.snap(window, to: zone)
        #expect(frame == CGRect(x: 1004, y: 29, width: 600, height: 900))
        #expect(window.position == inset.origin)
        #expect(window.size == CGSize(width: 600, height: 900))
    }

    @Test func anUnreadableSizeLeavesTheWindowAtTheInsetZone() {
        let window = FakeWindow()
        window.readableSize = false
        #expect(WindowMover.snap(window, to: zone) == inset)
        #expect(window.calls.last == .readSize)
    }

    @Test func anUnusableZoneTouchesNothing() {
        let window = FakeWindow()
        #expect(WindowMover.snap(window, to: CGRect(x: 0, y: 0, width: 0, height: 100)) == nil)
        #expect(window.calls.isEmpty)
    }
}
