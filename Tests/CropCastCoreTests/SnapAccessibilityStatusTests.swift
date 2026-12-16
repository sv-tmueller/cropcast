import Testing
@testable import CropCastCore

@Suite("SnapAccessibilityStatus")
struct SnapAccessibilityStatusTests {
    @Test func allowedSaysAllowedAndHasNoButton() {
        let status = SnapAccessibilityStatus.make(isEnabled: true, isTrusted: true)
        #expect(status.text == "Allowed")
        #expect(!status.showsOpenSettings)
    }

    @Test func allowedReadsTheSameWhileSnappingIsOff() {
        #expect(SnapAccessibilityStatus.make(isEnabled: false, isTrusted: true).text == "Allowed")
    }

    @Test func notAllowedWhileOnSaysWhatToDoAndOffersTheButton() {
        let status = SnapAccessibilityStatus.make(isEnabled: true, isTrusted: false)
        #expect(status.text.hasPrefix("Not allowed"))
        #expect(status.text.contains("Accessibility"))
        #expect(status.showsOpenSettings)
    }

    @Test func notAllowedWhileOffOnlyExplainsWhenItWillBeAsked() {
        let status = SnapAccessibilityStatus.make(isEnabled: false, isTrusted: false)
        #expect(status.text.hasPrefix("Not allowed"))
        #expect(status.text.contains("turn on"))
        #expect(!status.showsOpenSettings)
    }
}
