import Foundation
import Testing
import WindowSnap
@testable import CropCastCore

@Suite("SnapSetting")
struct SnapSettingTests {
    /// A throwaway defaults domain, removed when the test body returns.
    private func withDefaults(_ body: (UserDefaults, String) throws -> Void) throws {
        let suite = "CropCastTests.SnapSetting.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults, suite)
    }

    @Test func keysAreStableSoARenameCannotDropTheSetting() {
        #expect(SnapSetting.enabledKey == "CropCast.snapEnabled")
        #expect(SnapSetting.modifierKey == "CropCast.snapModifier")
    }

    @Test func nothingStoredMeansOffWithShift() throws {
        try withDefaults { defaults, _ in
            #expect(SnapSetting.loadEnabled(from: defaults) == false)
            #expect(SnapSetting.loadModifier(from: defaults) == .shift)
        }
    }

    @Test func enabledSurvivesANewDefaultsInstance() throws {
        try withDefaults { first, suite in
            SnapSetting.saveEnabled(true, to: first)
            let second = try #require(UserDefaults(suiteName: suite))
            #expect(SnapSetting.loadEnabled(from: second) == true)
            SnapSetting.saveEnabled(false, to: second)
            #expect(SnapSetting.loadEnabled(from: first) == false)
        }
    }

    @Test(arguments: SnapModifier.allCases)
    func everyModifierSurvivesANewDefaultsInstance(modifier: SnapModifier) throws {
        try withDefaults { first, suite in
            SnapSetting.saveModifier(modifier, to: first)
            let second = try #require(UserDefaults(suiteName: suite))
            #expect(SnapSetting.loadModifier(from: second) == modifier)
        }
    }

    @Test func modifierIsStoredAsItsRawValue() throws {
        try withDefaults { defaults, _ in
            SnapSetting.saveModifier(.option, to: defaults)
            #expect(defaults.string(forKey: SnapSetting.modifierKey) == "option")
        }
    }

    @Test(arguments: ["hyper", "", "SHIFT"])
    func anUnknownStoredModifierLoadsAsShift(stored: String) throws {
        try withDefaults { defaults, _ in
            defaults.set(stored, forKey: SnapSetting.modifierKey)
            #expect(SnapSetting.loadModifier(from: defaults) == .shift)
        }
    }

    @Test func aStoredModifierOfTheWrongTypeLoadsAsShift() throws {
        try withDefaults { defaults, _ in
            defaults.set(42, forKey: SnapSetting.modifierKey)
            #expect(SnapSetting.loadModifier(from: defaults) == .shift)
        }
    }

    @Test func enabledAndModifierAreIndependent() throws {
        try withDefaults { defaults, _ in
            SnapSetting.saveModifier(.command, to: defaults)
            #expect(SnapSetting.loadEnabled(from: defaults) == false)
            SnapSetting.saveEnabled(true, to: defaults)
            #expect(SnapSetting.loadModifier(from: defaults) == .command)
        }
    }
}
