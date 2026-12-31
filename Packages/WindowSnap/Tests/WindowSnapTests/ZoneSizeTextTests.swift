import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

/// The two lines of text the editor shows in a zone.
@Suite struct ZoneSizeTextTests {
    private let frame = CGRect(x: 0, y: 0, width: 2560, height: 1440)
    /// A 25 pt menu bar on top, no Dock.
    private let visibleFrame = CGRect(x: 0, y: 25, width: 2560, height: 1415)

    private func texts(_ tree: SplitTree) -> [ZoneSizeText?] {
        tree.zones(frame: frame, visibleFrame: visibleFrame).map {
            ZoneSizeText.lines(zone: $0.rect, visibleFrame: visibleFrame)
        }
    }

    @Test func thirdsShowTheSameTextInEachZone() {
        let third = ZoneSizeText(share: "33.3 % × 100 %", size: "845 × 1407")
        #expect(texts(SnapTemplate.thirds.tree) == [third, third, third])
    }

    @Test func theShareIsOfTheVisibleFrameNotOfTheScreen() {
        // Split at y 720: the menu bar takes 25 pt from the top zone only.
        let tree = SplitTree.split(Split(axis: .across, fraction: 0.5, first: .zone, second: .zone))
        #expect(texts(tree).map { $0?.share } == ["100 % × 49.1 %", "100 % × 50.9 %"])
    }

    @Test func aShareThatRoundsToAWholeNumberHasNoDecimalPlace() {
        // 49.96 % and 50.04 % both round to 50.0 %.
        let text = ZoneSizeText.lines(
            zone: CGRect(x: 0, y: 0, width: 4996, height: 5004),
            visibleFrame: CGRect(x: 0, y: 0, width: 10000, height: 10000)
        )
        #expect(text?.share == "50 % × 50 %")
    }

    @Test func theSizeIsRoundedToTheNearestPoint() {
        // The snapped window is 8 pt smaller: 492.4 × 292.6.
        let text = ZoneSizeText.lines(
            zone: CGRect(x: 0, y: 0, width: 500.4, height: 300.6),
            visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 1000)
        )
        #expect(text?.size == "492 × 293")
    }
}
