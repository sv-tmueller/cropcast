import Foundation
import Testing
import WindowSnap
@testable import CropCastCore

@Suite("SnapLayoutStore")
struct SnapLayoutStoreTests {
    private static let halves = SplitTree.split(
        Split(axis: .down, fraction: 0.5, first: .zone, second: .zone))
    private static let rows = SplitTree.split(
        Split(axis: .across, fraction: 0.25, first: .zone, second: .zone))
    /// A line that stops at another line: the nesting must survive storage.
    private static let nested = SplitTree.split(
        Split(axis: .down, fraction: 0.3, first: .zone, second: .split(
            Split(axis: .across, fraction: 0.6, first: .zone, second: .zone))))

    /// A throwaway defaults domain, removed when the test body returns.
    private func withDefaults(_ body: (UserDefaults, String) throws -> Void) throws {
        let suite = "CropCastTests.SnapLayoutStore.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults, suite)
    }

    @Test func keyIsStableSoARenameCannotDropTheLayouts() {
        #expect(SnapLayoutStore.key == "CropCast.snapLayouts")
    }

    @Test func nothingStoredMeansNoLayouts() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            #expect(store.allLayouts().isEmpty)
            #expect(store.layout(for: "screen-a") == nil)
        }
    }

    @Test func aLayoutRoundTripsPerDisplayKey() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "screen-a")
            store.set(Self.nested, for: "screen-b")
            #expect(store.layout(for: "screen-a") == Self.halves)
            #expect(store.layout(for: "screen-b") == Self.nested)
            #expect(store.layout(for: "screen-c") == nil)
            #expect(store.allLayouts() == ["screen-a": Self.halves, "screen-b": Self.nested])
        }
    }

    @Test func layoutsSurviveANewDefaultsInstance() throws {
        try withDefaults { first, suite in
            SnapLayoutStore(defaults: first).set(Self.nested, for: "screen-a")
            let second = try #require(UserDefaults(suiteName: suite))
            #expect(SnapLayoutStore(defaults: second).layout(for: "screen-a") == Self.nested)
        }
    }

    @Test func settingAgainReplacesTheLayout() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "screen-a")
            store.set(Self.rows, for: "screen-a")
            #expect(store.allLayouts() == ["screen-a": Self.rows])
        }
    }

    @Test func savingNilRemovesTheEntryAndLeavesTheOthers() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "screen-a")
            store.set(Self.rows, for: "screen-b")
            store.set(nil, for: "screen-a")
            #expect(store.allLayouts() == ["screen-b": Self.rows])
        }
    }

    @Test func savingASingleZoneRemovesTheEntry() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "screen-a")
            store.set(.zone, for: "screen-a")
            #expect(store.layout(for: "screen-a") == nil)
            #expect(store.allLayouts().isEmpty)
        }
    }

    @Test func savingASingleZoneNeverStoresOne() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(.zone, for: "screen-a")
            #expect(store.allLayouts().isEmpty)
        }
    }

    @Test func removingTheLastEntryLeavesNothingStored() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "screen-a")
            store.set(nil, for: "screen-a")
            #expect(defaults.object(forKey: SnapLayoutStore.key) == nil)
        }
    }

    @Test(arguments: [
        Data("not json".utf8),
        Data("[1, 2, 3]".utf8),
        Data(#"{"screen-a": {"type": "split"}}"#.utf8),
        Data(#"{"screen-a": {"type": "wedge"}}"#.utf8),
        Data(),
    ])
    func corruptDataLoadsAsNoLayouts(stored: Data) throws {
        try withDefaults { defaults, _ in
            defaults.set(stored, forKey: SnapLayoutStore.key)
            let store = SnapLayoutStore(defaults: defaults)
            #expect(store.allLayouts().isEmpty)
            #expect(store.layout(for: "screen-a") == nil)
        }
    }

    @Test func aStoredValueOfTheWrongTypeLoadsAsNoLayouts() throws {
        try withDefaults { defaults, _ in
            defaults.set("not data", forKey: SnapLayoutStore.key)
            #expect(SnapLayoutStore(defaults: defaults).allLayouts().isEmpty)
        }
    }

    @Test func corruptDataIsNotOverwrittenByLoading() throws {
        try withDefaults { defaults, _ in
            let corrupt = Data("not json".utf8)
            defaults.set(corrupt, forKey: SnapLayoutStore.key)
            let store = SnapLayoutStore(defaults: defaults)
            _ = store.allLayouts()
            _ = store.layout(for: "screen-a")
            #expect(defaults.data(forKey: SnapLayoutStore.key) == corrupt)
        }
    }

    @Test func theNextSaveReplacesCorruptData() throws {
        try withDefaults { defaults, _ in
            defaults.set(Data("not json".utf8), forKey: SnapLayoutStore.key)
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "screen-a")
            #expect(store.allLayouts() == ["screen-a": Self.halves])
        }
    }

    @Test func applySavesAndRemovesPerKey() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "keep-then-replace")
            store.set(Self.rows, for: "to-remove")
            store.set(Self.rows, for: "to-clear")

            store.apply([
                "keep-then-replace": Self.nested,
                "to-remove": nil,
                "to-clear": .zone,
                "brand-new": Self.halves,
            ])

            #expect(store.allLayouts() == [
                "keep-then-replace": Self.nested,
                "brand-new": Self.halves,
            ])
        }
    }

    @Test func applyLeavesKeysMissingFromTheResultUnchanged() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "unplugged-screen")
            store.set(Self.rows, for: "screen-a")

            store.apply(["screen-a": nil])

            #expect(store.allLayouts() == ["unplugged-screen": Self.halves])
        }
    }

    @Test func applyOfAnEmptyResultChangesNothing() throws {
        try withDefaults { defaults, _ in
            let store = SnapLayoutStore(defaults: defaults)
            store.set(Self.halves, for: "screen-a")
            store.apply([:])
            #expect(store.allLayouts() == ["screen-a": Self.halves])
        }
    }

    @Test func applyOfAnEmptyResultDoesNotOverwriteCorruptData() throws {
        try withDefaults { defaults, _ in
            let corrupt = Data("not json".utf8)
            defaults.set(corrupt, forKey: SnapLayoutStore.key)
            SnapLayoutStore(defaults: defaults).apply([:])
            #expect(defaults.data(forKey: SnapLayoutStore.key) == corrupt)
        }
    }
}
