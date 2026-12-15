import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

@Suite struct SnapTemplateTests {
    private let frame = CGRect(x: 0, y: 0, width: 1200, height: 800)

    private func widths(_ tree: SplitTree) -> [Double] {
        tree.zones(frame: frame, visibleFrame: frame).map { Double($0.rect.size.width) }
    }

    private func expectWidths(_ actual: [Double], _ expected: [Double]) {
        #expect(actual.count == expected.count)
        for (a, e) in zip(actual, expected) {
            #expect(abs(a - e) < 1e-9)
        }
    }

    @Test func offersTheFourTemplatesInMenuOrder() {
        #expect(SnapTemplate.allCases == [.halves, .thirds, .oneTwoOne, .clear])
    }

    @Test func halvesMakeTwoEqualColumns() {
        expectWidths(widths(SnapTemplate.halves.tree), [600, 600])
    }

    @Test func thirdsMakeThreeEqualColumns() {
        expectWidths(widths(SnapTemplate.thirds.tree), [400, 400, 400])
    }

    @Test func oneTwoOneMakesAQuarterAHalfAndAQuarter() {
        expectWidths(widths(SnapTemplate.oneTwoOne.tree), [300, 600, 300])
    }

    @Test func columnsSpanTheFullHeight() {
        for template in [SnapTemplate.halves, .thirds, .oneTwoOne] {
            for zone in template.tree.zones(frame: frame, visibleFrame: frame) {
                #expect(zone.rect.origin.y == 0)
                #expect(zone.rect.size.height == 800)
            }
        }
    }

    @Test func clearIsASingleZoneWhichMeansNoLayout() {
        #expect(SnapTemplate.clear.tree == .zone)
        #expect(SnapTemplate.clear.tree.layout == nil)
    }

    @Test func theOtherTemplatesAreLayouts() {
        for template in [SnapTemplate.halves, .thirds, .oneTwoOne] {
            #expect(template.tree.layout != nil)
        }
    }

    @Test func templatesCanBeEditedRightAwayOnA1920ptScreen() {
        // The first line of every template can be moved without hitting the floor.
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        for template in [SnapTemplate.halves, .thirds, .oneTwoOne] {
            #expect(template.tree.movingLine(at: .root, to: 0.5, in: screen) != nil)
        }
    }
}
