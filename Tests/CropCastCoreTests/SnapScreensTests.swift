import Testing
import WindowSnap
@testable import CropCastCore

@Suite("SnapScreens")
struct SnapScreensTests {
    private static let halves = SplitTree.split(
        Split(axis: .down, fraction: 0.5, first: .zone, second: .zone))
    private static let rows = SplitTree.split(
        Split(axis: .across, fraction: 0.25, first: .zone, second: .zone))

    private let ultrawide = SnapScreen(id: 10, key: "uuid-ultra", name: "Ultrawide", isVirtual: false)
    private let builtIn = SnapScreen(id: 20, key: "uuid-built-in", name: "Built-in", isVirtual: false)
    private let virtual = SnapScreen(id: 30, key: "uuid-virtual", name: "CropCast", isVirtual: true)

    @Test func eachScreenGetsTheLayoutStoredUnderItsKey() {
        let stored = ["uuid-ultra": Self.halves, "uuid-built-in": Self.rows]
        let mapped = SnapScreens.watcherLayouts(stored: stored, screens: [ultrawide, builtIn])
        #expect(mapped == [10: Self.halves, 20: Self.rows])
    }

    @Test func aScreenWithoutAStoredLayoutHasNoEntry() {
        let mapped = SnapScreens.watcherLayouts(
            stored: ["uuid-ultra": Self.halves], screens: [ultrawide, builtIn])
        #expect(mapped == [10: Self.halves])
    }

    @Test func aStoredLayoutOfAnUnpluggedScreenIsLeftOut() {
        let mapped = SnapScreens.watcherLayouts(
            stored: ["uuid-gone": Self.halves], screens: [ultrawide])
        #expect(mapped.isEmpty)
    }

    @Test func theVirtualDisplayNeverGetsZonesEvenIfALayoutIsStoredForIt() {
        let mapped = SnapScreens.watcherLayouts(
            stored: ["uuid-virtual": Self.halves, "uuid-ultra": Self.halves],
            screens: [ultrawide, virtual])
        #expect(mapped == [10: Self.halves])
    }

    @Test func nothingStoredMapsToNothing() {
        #expect(SnapScreens.watcherLayouts(stored: [:], screens: [ultrawide, builtIn]).isEmpty)
    }

    @Test func noLayoutNamesListsPhysicalScreensWithoutOneInScreenOrder() {
        let names = SnapScreens.namesWithoutLayout(
            stored: ["uuid-built-in": Self.rows], screens: [virtual, ultrawide, builtIn])
        #expect(names == ["Ultrawide"])
    }

    @Test func noLayoutNamesIsEmptyWhenEveryPhysicalScreenHasOne() {
        let names = SnapScreens.namesWithoutLayout(
            stored: ["uuid-ultra": Self.halves, "uuid-built-in": Self.rows], screens: [ultrawide, builtIn, virtual])
        #expect(names.isEmpty)
    }
}
