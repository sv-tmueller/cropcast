import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import WindowSnap

/// Two screens side by side in AX space; "main" has a 25 pt menu bar.
@Suite struct LayoutEditorStateTests {
    private let main = EditorScreen(
        key: "main",
        frame: CGRect(x: 0, y: 0, width: 1000, height: 800),
        visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 775)
    )
    private let side = EditorScreen(
        key: "side",
        frame: CGRect(x: 1000, y: 0, width: 2000, height: 800),
        visibleFrame: CGRect(x: 1000, y: 0, width: 2000, height: 800)
    )
    private let halves = SnapTemplate.halves.tree

    private func state(_ layouts: [String: SplitTree] = [:], toolbar: String = "main") -> LayoutEditorState {
        LayoutEditorState(screens: [main, side], layouts: layouts, toolbarScreenKey: toolbar)
    }

    /// The result's entry for `key`: `.some(nil)` is "saved as no layout", `nil` is "no entry".
    private func entry(_ outcome: EditorOutcome?, _ key: String) -> SplitTree?? {
        guard case .saved(let map)? = outcome else { return nil }
        return map[key]
    }

    // MARK: start

    @Test func aScreenWithoutALayoutStartsAsASingleZone() {
        let state = state(["main": halves])
        #expect(state.tree(for: "main") == halves)
        #expect(state.tree(for: "side") == .zone)
    }

    @Test func nothingIsSelectedAtStart() {
        #expect(state().selection == nil)
        #expect(state().actions == .none)
    }

    @Test func geometryComesFromTheScreensOwnFrames() {
        let state = state(["main": halves])
        #expect(state.zones(for: "main").map(\.rect) == [
            CGRect(x: 0, y: 25, width: 500, height: 775), CGRect(x: 500, y: 25, width: 500, height: 775),
        ])
        #expect(state.lines(for: "main").count == 1)
        #expect(state.zones(for: "side").count == 1)
        #expect(state.zones(for: "nope").isEmpty)
        #expect(state.lines(for: "nope").isEmpty)
    }

    // MARK: selection

    @Test func clickingAZoneSelectsIt() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 700, y: 300), onScreen: "main")
        #expect(state.selection == EditorSelection(screenKey: "main", path: NodePath([.second])))
    }

    @Test func clickingAZoneOfAnotherScreenMovesTheSelectionThere() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 700, y: 300), onScreen: "main")
        state.selectZone(at: CGPoint(x: 2000, y: 300), onScreen: "side")
        #expect(state.selection == EditorSelection(screenKey: "side", path: .root))
    }

    @Test func clickingOutsideEveryZoneKeepsTheSelection() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 700, y: 300), onScreen: "main")
        state.selectZone(at: CGPoint(x: 700, y: 10), onScreen: "main")
        #expect(state.selection?.path == NodePath([.second]))
    }

    @Test func clickingAnUnknownScreenChangesNothing() {
        var state = state()
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "nope")
        #expect(state.selection == nil)
    }

    @Test func clearingTheSelectionLeavesNothingSelected() {
        var state = state()
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        state.clearSelection()
        #expect(state.selection == nil)
    }

    // MARK: enabled actions

    @Test func theRootZoneCanSplitEitherWayButNotMerge() {
        var state = state()
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        #expect(state.actions == EditorActions(splitAcross: true, splitDown: true, merge: false))
    }

    @Test func aZoneBelowTheRootCanMerge() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        #expect(state.actions.merge)
    }

    @Test func aSplitIsDisabledWhereAHalfWouldBeBelowTheFloor() {
        // Each half of the main screen is 500 wide and 775 tall visible, 800 in the frame:
        // another vertical split gives 250 wide halves (fine), then 125 (refused).
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        state.splitSelected(.down)
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        #expect(state.actions == EditorActions(splitAcross: true, splitDown: false, merge: true))
    }

    // MARK: split and merge

    @Test func splittingTheSelectedZoneEditsOnlyItsScreen() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 1500, y: 300), onScreen: "side")
        state.splitSelected(.across)
        #expect(state.tree(for: "side") == .split(Split(axis: .across, fraction: 0.5, first: .zone, second: .zone)))
        #expect(state.tree(for: "main") == halves)
    }

    @Test func afterASplitTheFirstNewZoneIsSelected() {
        var state = state()
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        state.splitSelected(.down)
        #expect(state.selection == EditorSelection(screenKey: "main", path: NodePath([.first])))
    }

    @Test func aRefusedSplitChangesNothing() {
        let tiny = EditorScreen(key: "tiny", frame: CGRect(x: 0, y: 0, width: 300, height: 300), visibleFrame: CGRect(x: 0, y: 0, width: 300, height: 300))
        var state = LayoutEditorState(screens: [tiny], layouts: [:], toolbarScreenKey: "tiny")
        state.selectZone(at: CGPoint(x: 5, y: 5), onScreen: "tiny")
        state.splitSelected(.down)
        #expect(state.tree(for: "tiny") == .zone)
        #expect(state.selection?.path == .root)
    }

    @Test func splittingWithNothingSelectedChangesNothing() {
        var state = state()
        state.splitSelected(.down)
        #expect(state.tree(for: "main") == .zone)
    }

    @Test func mergingJoinsTheZoneWithItsSiblingAndSelectsTheResult() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 700, y: 300), onScreen: "main")
        state.mergeSelected()
        #expect(state.tree(for: "main") == .zone)
        #expect(state.selection == EditorSelection(screenKey: "main", path: .root))
    }

    @Test func mergingTheRootIsRefused() {
        var state = state()
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        state.mergeSelected()
        #expect(state.tree(for: "main") == .zone)
        #expect(state.selection?.path == .root)
    }

    // MARK: moving a line

    @Test func draggingAHandleMovesItsLineToThePointer() {
        var state = state(["main": halves])
        state.moveLine(onScreen: "main", at: .root, toPointer: CGPoint(x: 600, y: 400))
        #expect(state.tree(for: "main") == .split(Split(axis: .down, fraction: 0.6, first: .zone, second: .zone)))
    }

    @Test func draggingAHorizontalLineUsesTheVerticalPointerPosition() {
        let across = SplitTree.split(Split(axis: .across, fraction: 0.5, first: .zone, second: .zone))
        var state = state(["main": across])
        state.moveLine(onScreen: "main", at: .root, toPointer: CGPoint(x: 5, y: 560))
        #expect(state.tree(for: "main") == .split(Split(axis: .across, fraction: 0.7, first: .zone, second: .zone)))
    }

    @Test func aLineInAScreenWithAnOriginIsMeasuredFromThatOrigin() {
        let thirds = SnapTemplate.halves.tree
        var state = state(["side": thirds])
        // side starts at x 1000 and is 2000 wide: x 1800 is a fraction of 0.4.
        state.moveLine(onScreen: "side", at: .root, toPointer: CGPoint(x: 1800, y: 400))
        #expect(state.tree(for: "side") == .split(Split(axis: .down, fraction: 0.4, first: .zone, second: .zone)))
    }

    @Test func draggingClicksOntoAThirdAndStopsAtTheFloor() {
        var state = state(["main": halves])
        state.moveLine(onScreen: "main", at: .root, toPointer: CGPoint(x: 338, y: 400))
        guard case .split(let detent) = state.tree(for: "main") else {
            Issue.record("not a split")
            return
        }
        #expect(detent.fraction == 1.0 / 3.0)
        state.moveLine(onScreen: "main", at: .root, toPointer: CGPoint(x: 20, y: 400))
        guard case .split(let floored) = state.tree(for: "main") else {
            Issue.record("not a split")
            return
        }
        #expect(floored.fraction == 0.2)
    }

    @Test func movingALineOfAMissingSplitChangesNothing() {
        var state = state(["main": halves])
        state.moveLine(onScreen: "main", at: NodePath([.first]), toPointer: CGPoint(x: 600, y: 400))
        state.moveLine(onScreen: "nope", at: .root, toPointer: CGPoint(x: 600, y: 400))
        #expect(state.tree(for: "main") == halves)
    }

    @Test func movingALineKeepsTheSelection() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 700, y: 300), onScreen: "main")
        state.moveLine(onScreen: "main", at: .root, toPointer: CGPoint(x: 600, y: 400))
        #expect(state.selection?.path == NodePath([.second]))
    }

    // MARK: templates

    @Test func aTemplateReplacesTheTreeOfTheSelectedZonesScreenOnly() {
        var state = state(["main": halves, "side": halves])
        state.selectZone(at: CGPoint(x: 1500, y: 300), onScreen: "side")
        state.applyTemplate(.thirds)
        #expect(state.tree(for: "side") == SnapTemplate.thirds.tree)
        #expect(state.tree(for: "main") == halves)
    }

    @Test func withNothingSelectedATemplateReplacesTheToolbarsScreen() {
        var state = state(["main": halves, "side": halves], toolbar: "side")
        state.applyTemplate(.oneTwoOne)
        #expect(state.tree(for: "side") == SnapTemplate.oneTwoOne.tree)
        #expect(state.tree(for: "main") == halves)
    }

    @Test func aTemplateClearsTheSelectionBecauseItsPathMeansNothingNow() {
        var state = state(["main": halves])
        state.selectZone(at: CGPoint(x: 700, y: 300), onScreen: "main")
        state.applyTemplate(.thirds)
        #expect(state.selection == nil)
    }

    @Test func clearGoesBackToASingleZone() {
        var state = state(["main": halves])
        state.applyTemplate(.clear)
        #expect(state.tree(for: "main") == .zone)
    }

    @Test func aTemplateIsAppliedToAScreenWithoutALayoutToo() {
        var state = state(toolbar: "side")
        state.applyTemplate(.halves)
        #expect(state.tree(for: "side") == halves)
    }

    // MARK: keys

    @Test func returnSavesEveryScreen() {
        var state = state(["main": halves])
        let used = state.handle(.returnKey)
        #expect(used)
        #expect(entry(state.outcome, "main") == .some(.some(halves)))
        #expect(entry(state.outcome, "side") == .some(.none))
    }

    @Test func escapeCancels() {
        var state = state(["main": halves])
        let used = state.handle(.escape)
        #expect(used)
        #expect(state.outcome == .cancelled)
    }

    @Test func otherKeysAreIgnored() {
        var state = state(["main": halves])
        let used = state.handle(.other)
        #expect(!used)
        #expect(state.outcome == nil)
        #expect(state.tree(for: "main") == halves)
    }

    @Test func doneAndCancelButtonsDoWhatReturnAndEscapeDo() {
        var done = state(["main": halves])
        done.done()
        #expect(done.outcome == .saved(["main": halves, "side": nil]))
        var cancelled = state(["main": halves])
        cancelled.cancel()
        #expect(cancelled.outcome == .cancelled)
    }

    // MARK: result

    @Test func aSingleZoneIsSavedAsNoLayout() {
        var state = state(["main": halves])
        state.applyTemplate(.clear)
        state.done()
        #expect(entry(state.outcome, "main") == .some(.none))
    }

    @Test func theResultHasAnEntryForEveryScreen() {
        var state = state()
        state.done()
        guard case .saved(let map)? = state.outcome else {
            Issue.record("not saved")
            return
        }
        #expect(Set(map.keys) == ["main", "side"])
    }

    @Test func cancelledEditsAreNotInTheOutcome() {
        var state = state(["main": halves])
        state.applyTemplate(.thirds)
        state.cancel()
        #expect(state.outcome == .cancelled)
    }

    @Test func oncefinishedNothingChangesAnyMore() {
        var state = state(["main": halves])
        state.done()
        state.applyTemplate(.thirds)
        state.selectZone(at: CGPoint(x: 5, y: 300), onScreen: "main")
        state.cancel()
        let used = state.handle(.escape)
        #expect(!used)
        #expect(state.tree(for: "main") == halves)
        #expect(state.selection == nil)
        #expect(state.outcome == .saved(["main": halves, "side": nil]))
    }
}
