import CoreGraphics
import Foundation
import Testing
@testable import RegionFrame

/// None of these tests calls `show()`, so no panel is ordered on screen. Frames
/// are placed with `apply(preset:)`, like the lock tests do.
@MainActor
@Suite struct FrameShapeOverlayTests {
    private let display = CGMainDisplayID()

    private func screenFrame() throws -> CGRect {
        try #require(DisplayIdentity.screen(for: display)).frame
    }

    private func rect(of overlay: FrameOverlay) throws -> CGRect {
        try #require(overlay.region).rect
    }

    @Test func theDefaultShapeIsSixteenNine() {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        #expect(FrameOverlay(defaults: suite.defaults).shape == .sixteenNine)
    }

    @Test func settingTheShapeBeforeAnyPlacementOnlyStoresIt() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        var changes = 0
        overlay.regionDidChange = { _ in changes += 1 }

        overlay.shape = .fourThree
        #expect(overlay.shape == .fourThree)
        #expect(overlay.region == nil)
        #expect(changes == 0)
        #expect(suite.defaults.data(forKey: "RegionFrame.state.v1") == nil)

        overlay.apply(preset: .center, on: display)
        expectValidFourThree(try rect(of: overlay), in: try screenFrame())
    }

    @Test func presetsFollowTheShape() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        let frame = try screenFrame()

        overlay.shape = .fourThree
        for preset in RegionPreset.allCases {
            overlay.apply(preset: preset, on: display)
            expectValidFourThree(try rect(of: overlay), in: frame)
        }
    }

    @Test func switchingShapeWhileIdleRefitsTheFrameOnItsDisplay() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        overlay.apply(preset: .center, on: display)
        let before = try rect(of: overlay)
        let frame = try screenFrame()
        var fired: [FrameRegion] = []
        overlay.regionDidChange = { fired.append($0) }

        overlay.shape = .fourThree

        let after = try rect(of: overlay)
        #expect(overlay.region?.displayID == display)
        #expect(after == FrameGeometry.refit(before, to: .fourThree, in: frame))
        expectValidFourThree(after, in: frame)
        #expect(fired.map(\.rect) == (after == before ? [] : [after]))

        // The refit is saved like a preset.
        let local = try #require(FrameStore(defaults: suite.defaults).load().localRect(forDisplay: DisplayIdentity.key(for: display)))
        #expect(local == after.offsetBy(dx: -frame.minX, dy: -frame.minY))
    }

    @Test func switchingBackAndForthKeepsTheFrameValid() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        let frame = try screenFrame()
        overlay.apply(preset: .left, on: display)

        overlay.shape = .fourThree
        expectValidFourThree(try rect(of: overlay), in: frame)
        overlay.shape = .free
        let free = try rect(of: overlay)
        #expect(frame.contains(free) && free.width >= 360 && free.height >= 360)
        overlay.shape = .sixteenNine
        expectValid(try rect(of: overlay), in: frame)
    }

    @Test func switchingToFreeKeepsTheCurrentRect() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        overlay.shape = .fourThree
        overlay.apply(preset: .center, on: display)
        let before = try rect(of: overlay)
        var changes = 0
        overlay.regionDidChange = { _ in changes += 1 }

        overlay.shape = .free

        #expect(try rect(of: overlay) == before)
        #expect(changes == 0)
    }

    @Test func freePresetsKeepTheCurrentRatio() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        overlay.shape = .fourThree
        overlay.apply(preset: .center, on: display)
        overlay.shape = .free
        let frame = try screenFrame()

        overlay.apply(preset: .left, on: display)
        let result = try rect(of: overlay)
        #expect(abs(result.width / result.height - 4.0 / 3.0) < 0.01)
        #expect(frame.contains(result))
    }

    @Test func theShapeIsIgnoredWhileLive() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        overlay.apply(preset: .center, on: display)
        let before = try rect(of: overlay)
        var changes = 0
        overlay.regionDidChange = { _ in changes += 1 }

        overlay.style = .live
        overlay.shape = .fourThree
        #expect(overlay.shape == .sixteenNine)
        #expect(try rect(of: overlay) == before)
        #expect(changes == 0)

        overlay.style = .idle
        overlay.shape = .fourThree
        #expect(overlay.shape == .fourThree)
        expectValidFourThree(try rect(of: overlay), in: try screenFrame())
    }

    @Test func switchingTheShapeCancelsADragInProgress() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        overlay.apply(preset: .center, on: display)
        let start = try rect(of: overlay)
        let corner = CGPoint(x: start.minX + 2, y: start.minY + 2)
        let delegate = try #require(overlay.panels[0].borderView.delegate)

        delegate.borderMouseDown(at: corner)
        overlay.shape = .fourThree
        let refitted = try rect(of: overlay)
        delegate.borderMouseDragged(to: CGPoint(x: corner.x + 100, y: corner.y + 100))
        #expect(try rect(of: overlay) == refitted)
    }

    @Test func dragsFollowTheShape() throws {
        let suite = TestSuite()
        defer { suite.cleanUp() }
        let overlay = FrameOverlay(defaults: suite.defaults)
        overlay.shape = .fourThree
        overlay.apply(preset: .center, on: display)
        let start = try rect(of: overlay)
        let corner = CGPoint(x: start.minX + 2, y: start.minY + 2)
        let delegate = try #require(overlay.panels[0].borderView.delegate)

        delegate.borderMouseDown(at: corner)
        delegate.borderMouseDragged(to: CGPoint(x: corner.x + 100, y: corner.y + 100))
        let dragged = try rect(of: overlay)
        #expect(dragged.width < start.width)
        expectValidFourThree(dragged, in: try screenFrame())
    }
}
