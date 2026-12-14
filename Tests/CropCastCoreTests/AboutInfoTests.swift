import Foundation
import Testing
@testable import CropCastCore

@Suite("AboutInfo version")
struct AboutInfoVersionTests {
    @Test func bundleVersionIsShownAsIs() {
        #expect(AboutInfo.version(bundleValue: "0.1.0") == "0.1.0")
    }

    @Test func noBundleValueMeansDevelopment() {
        #expect(AboutInfo.version(bundleValue: nil) == "development")
    }

    @Test func anEmptyOrBlankValueMeansDevelopment() {
        #expect(AboutInfo.version(bundleValue: "") == "development")
        #expect(AboutInfo.version(bundleValue: "  \n") == "development")
    }

    @Test func aValueOfTheWrongTypeMeansDevelopment() {
        #expect(AboutInfo.version(bundleValue: 1) == "development")
        #expect(AboutInfo.version(bundleValue: ["0.1.0"]) == "development")
    }

    @Test func surroundingWhitespaceIsTrimmed() {
        #expect(AboutInfo.version(bundleValue: " 1.2.3 ") == "1.2.3")
    }
}

@Suite("AboutInfo donate URL")
struct AboutInfoDonateTests {
    @Test func theShippedConstantIsEmptyUntilTheOwnerPicksAProvider() {
        #expect(AboutInfo.donateURLString == "")
    }

    @Test func theShippedConstantHidesTheDonatePart() {
        #expect(AboutInfo.donateURL == nil)
    }

    @Test(arguments: ["", " ", "\n\t"])
    func anEmptyStringHidesTheDonatePart(value: String) {
        #expect(AboutInfo.donateURL(from: value) == nil)
    }

    @Test func anHttpsURLShowsTheDonatePart() {
        #expect(AboutInfo.donateURL(from: "https://ko-fi.com/cropcast") == URL(string: "https://ko-fi.com/cropcast"))
    }

    @Test func anHttpURLShowsTheDonatePart() {
        #expect(AboutInfo.donateURL(from: "http://example.com/tip")?.absoluteString == "http://example.com/tip")
    }

    @Test func surroundingWhitespaceIsTrimmed() {
        #expect(AboutInfo.donateURL(from: "  https://ko-fi.com/cropcast\n")?.absoluteString == "https://ko-fi.com/cropcast")
    }

    @Test(arguments: [
        "ko-fi.com/cropcast",
        "file:///etc/passwd",
        "javascript:alert(1)",
        "mailto:me@example.com",
        "https://",
        "https:///path",
        "not a url",
    ])
    func aValueThatCannotLeadToAWebPageHidesTheDonatePart(value: String) {
        #expect(AboutInfo.donateURL(from: value) == nil)
    }
}
