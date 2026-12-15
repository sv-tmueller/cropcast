import Foundation
import Testing
@testable import WindowSnap

@Suite struct SnapModifierTests {
    @Test func offersTheFourKeysShiftFirst() {
        #expect(SnapModifier.allCases == [.shift, .control, .option, .command])
    }

    @Test func rawValuesAreStableBecauseTheAppStoresThem() {
        #expect(SnapModifier.allCases.map(\.rawValue) == ["shift", "control", "option", "command"])
    }

    @Test func roundTripsThroughJSON() throws {
        let data = try JSONEncoder().encode([SnapModifier.option])
        #expect(try JSONDecoder().decode([SnapModifier].self, from: data) == [.option])
    }
}
