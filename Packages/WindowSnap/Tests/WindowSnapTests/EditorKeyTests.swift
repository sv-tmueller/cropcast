import Testing
@testable import WindowSnap

@Suite struct EditorKeyTests {
    @Test func returnAndKeypadEnterAreReturn() {
        #expect(EditorKey(keyCode: 36) == .returnKey)
        #expect(EditorKey(keyCode: 76) == .returnKey)
    }

    @Test func escapeIsEscape() {
        #expect(EditorKey(keyCode: 53) == .escape)
    }

    @Test func everyOtherKeyIsOther() {
        // Space, Tab, Delete, the letter A, an arrow.
        for code: UInt16 in [49, 48, 51, 0, 123] {
            #expect(EditorKey(keyCode: code) == .other)
        }
    }
}
