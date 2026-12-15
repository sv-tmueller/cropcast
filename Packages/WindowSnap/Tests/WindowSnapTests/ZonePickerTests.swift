import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

/// All rects in AX space (y down, origin top-left of the primary screen).
@Suite struct ZonePickerTests {
    private let halves = SnapTemplate.halves.tree

    private func screen(
        id: UInt32,
        frame: CGRect,
        visibleFrame: CGRect? = nil,
        layout: SplitTree?,
        isVirtual: Bool = false
    ) -> SnapScreen {
        SnapScreen(id: id, frame: frame, visibleFrame: visibleFrame ?? frame, layout: layout, isVirtual: isVirtual)
    }

    private var primary: SnapScreen {
        screen(id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 800),
               visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 775), layout: halves)
    }

    private var rightOfPrimary: SnapScreen {
        screen(id: 2, frame: CGRect(x: 1000, y: 0, width: 2000, height: 800), layout: SnapTemplate.thirds.tree)
    }

    @Test func showsTheZonesOfTheScreenUnderThePointerOnly() {
        let target = ZonePicker.target(at: CGPoint(x: 1500, y: 400), screens: [primary, rightOfPrimary])
        #expect(target?.screenIndex == 1)
        #expect(target?.zones.count == 3)
    }

    @Test func theHoveredZoneIsTheOneUnderThePointer() {
        let target = ZonePicker.target(at: CGPoint(x: 700, y: 400), screens: [primary, rightOfPrimary])
        #expect(target?.screenIndex == 0)
        #expect(target?.hovered?.path == NodePath([.second]))
        #expect(target?.hovered?.rect == CGRect(x: 500, y: 25, width: 500, height: 775))
    }

    @Test func overTheMenuBarThereAreZonesButNoHoveredZone() {
        let target = ZonePicker.target(at: CGPoint(x: 100, y: 10), screens: [primary])
        #expect(target?.zones.count == 2)
        #expect(target?.hovered == nil)
    }

    @Test func aScreenWithoutALayoutHasNoTarget() {
        let bare = screen(id: 3, frame: CGRect(x: 0, y: 0, width: 1000, height: 800), layout: nil)
        #expect(ZonePicker.target(at: CGPoint(x: 10, y: 10), screens: [bare]) == nil)
    }

    @Test func aSingleZoneLayoutHasNoTarget() {
        let single = screen(id: 3, frame: CGRect(x: 0, y: 0, width: 1000, height: 800), layout: .zone)
        #expect(ZonePicker.target(at: CGPoint(x: 10, y: 10), screens: [single]) == nil)
    }

    @Test func theVirtualDisplayHasNoTarget() {
        let virtual = screen(id: 9, frame: CGRect(x: 0, y: 0, width: 1000, height: 800), layout: halves, isVirtual: true)
        #expect(ZonePicker.target(at: CGPoint(x: 10, y: 10), screens: [virtual]) == nil)
    }

    @Test func aPointerOutsideEveryScreenHasNoTarget() {
        #expect(ZonePicker.target(at: CGPoint(x: -50, y: 10), screens: [primary]) == nil)
    }

    @Test func zonesOnAScreenLeftAndAboveThePrimaryUseThatScreensSpace() {
        let farTopLeft = screen(id: 4, frame: CGRect(x: -1920, y: -1080, width: 1920, height: 1080), layout: halves)
        let target = ZonePicker.target(at: CGPoint(x: -100, y: -500), screens: [primary, farTopLeft])
        #expect(target?.screenIndex == 1)
        #expect(target?.hovered?.rect == CGRect(x: -960, y: -1080, width: 960, height: 1080))
    }
}
