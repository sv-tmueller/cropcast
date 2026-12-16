import Foundation
import Testing
@testable import CropCastCore

@Suite("SnapPlan")
struct SnapPlanTests {
    @Test func defaultSettingsDoNotStartTheWatcherOrPollOrPrompt() {
        // Off is the default, with or without Accessibility.
        for trusted in [false, true] {
            let plan = SnapPlan.make(isEnabled: false, isTrusted: trusted)
            #expect(plan.watcherRuns == false)
            #expect(plan.pollsForGrant == false)
        }
        #expect(!SnapPlan.shouldPrompt(wasEnabled: false, isEnabled: false, isTrusted: false))
    }

    /// Must not break: with snapping off (the default) the app behaves as before.
    @Test func freshDefaultsGiveNoMenuEntryNoWatcherNoPromptAndNoPolling() throws {
        let suite = "CropCastTests.SnapPlan.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let isEnabled = SnapSetting.loadEnabled(from: defaults)
        #expect(isEnabled == false)
        let entries = AppState().menuEntries(isSnapEnabled: isEnabled)
        #expect(!entries.contains(.item(title: "Edit Snap Layout…", action: .editSnapLayout)))
        for trusted in [false, true] {
            #expect(SnapPlan.make(isEnabled: isEnabled, isTrusted: trusted)
                == SnapPlan(watcherRuns: false, pollsForGrant: false))
            #expect(!SnapPlan.shouldPrompt(wasEnabled: isEnabled, isEnabled: isEnabled, isTrusted: trusted))
        }
    }

    @Test func onAndAllowedStartsTheWatcherWithoutPolling() {
        let plan = SnapPlan.make(isEnabled: true, isTrusted: true)
        #expect(plan.watcherRuns)
        #expect(!plan.pollsForGrant)
    }

    @Test func onButNotAllowedSnapsNothingAndWatchesForTheGrant() {
        let plan = SnapPlan.make(isEnabled: true, isTrusted: false)
        #expect(!plan.watcherRuns)
        #expect(plan.pollsForGrant)
    }

    @Test func turningTheSwitchOnWithoutAccessibilityAsksOnce() {
        #expect(SnapPlan.shouldPrompt(wasEnabled: false, isEnabled: true, isTrusted: false))
    }

    @Test func noPromptWhenAlreadyAllowedAlreadyOnOrTurnedOff() {
        #expect(!SnapPlan.shouldPrompt(wasEnabled: false, isEnabled: true, isTrusted: true))
        // Launching with the switch already on never prompts.
        #expect(!SnapPlan.shouldPrompt(wasEnabled: true, isEnabled: true, isTrusted: false))
        #expect(!SnapPlan.shouldPrompt(wasEnabled: true, isEnabled: false, isTrusted: false))
    }
}
