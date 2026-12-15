import Foundation
import Testing
@testable import WindowSnap

@Suite struct EligibilityTests {
    private let ownPID: Int32 = 4242

    private func facts(
        pid: Int32 = 100,
        isFullScreen: Bool = false,
        roles: [String] = ["AXStaticText", "AXWindow", "AXStandardWindow"],
        onVirtualDisplay: Bool = false
    ) -> SnapWindowFacts {
        SnapWindowFacts(pid: pid, isFullScreen: isFullScreen, roles: roles, onVirtualDisplay: onVirtualDisplay)
    }

    @Test func anOrdinaryWindowOfAnotherAppCanSnap() {
        #expect(SnapEligibility.canSnap(facts(), ownPID: ownPID))
    }

    @Test func aFullScreenWindowNeverSnaps() {
        #expect(!SnapEligibility.canSnap(facts(isFullScreen: true), ownPID: ownPID))
    }

    @Test func aSheetNeverSnaps() {
        #expect(!SnapEligibility.canSnap(facts(roles: ["AXButton", "AXSheet", "AXWindow"]), ownPID: ownPID))
    }

    @Test func aSheetSubroleNeverSnaps() {
        #expect(!SnapEligibility.canSnap(facts(roles: ["AXWindow", "AXSheet"]), ownPID: ownPID))
    }

    @Test func cropCastsOwnWindowsNeverSnap() {
        #expect(!SnapEligibility.canSnap(facts(pid: ownPID), ownPID: ownPID))
    }

    @Test func aWindowOnTheVirtualDisplayNeverSnaps() {
        #expect(!SnapEligibility.canSnap(facts(onVirtualDisplay: true), ownPID: ownPID))
    }

    @Test func aDialogOrFloatingWindowCanSnap() {
        #expect(SnapEligibility.canSnap(facts(roles: ["AXWindow", "AXDialog"]), ownPID: ownPID))
        #expect(SnapEligibility.canSnap(facts(roles: ["AXWindow", "AXFloatingWindow"]), ownPID: ownPID))
    }
}
