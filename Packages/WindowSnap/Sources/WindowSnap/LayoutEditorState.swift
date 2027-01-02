import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// One screen the editor opens on. Rects share one top-left-origin space (the
/// pointer is converted into it by the caller); the editor only ever works
/// with them relative to each other.
public struct EditorScreen: Equatable, Sendable {
    /// The screen's persistent key; the editor's result is keyed by it.
    public let key: String
    public let frame: CGRect
    public let visibleFrame: CGRect

    public init(key: String, frame: CGRect, visibleFrame: CGRect) {
        self.key = key
        self.frame = frame
        self.visibleFrame = visibleFrame
    }
}

/// The selected zone: which screen, and where in that screen's tree.
public struct EditorSelection: Equatable, Sendable {
    public let screenKey: String
    public let path: NodePath

    public init(screenKey: String, path: NodePath) {
        self.screenKey = screenKey
        self.path = path
    }
}

/// Which buttons of the selected zone's bar are enabled.
public struct EditorActions: Equatable, Sendable {
    public static let none = EditorActions(splitAcross: false, splitDown: false, merge: false)

    public let splitAcross: Bool
    public let splitDown: Bool
    public let merge: Bool

    public init(splitAcross: Bool, splitDown: Bool, merge: Bool) {
        self.splitAcross = splitAcross
        self.splitDown = splitDown
        self.merge = merge
    }
}

/// The keys the editor reacts to; every other key is `.other` and ignored.
public enum EditorKey: Equatable, Sendable {
    case returnKey
    case escape
    case other

    /// The key for a macOS virtual key code: Return (36) and the keypad's
    /// Enter (76) are Return, 53 is Escape.
    public init(keyCode: UInt16) {
        switch keyCode {
        case 36, 76: self = .returnKey
        case 53: self = .escape
        default: self = .other
        }
    }
}

/// How the editor ended.
public enum EditorOutcome: Equatable, Sendable {
    /// Done: every screen's layout, keyed by screen. A screen left as a
    /// single zone maps to nil, which means "no layout".
    case saved([String: SplitTree?])
    /// Cancel: nothing is stored.
    case cancelled
}

/// What the on-screen editor holds while it is open: a tree per screen, the
/// selected zone, and finally the outcome. Pure; the editor windows only draw
/// it and forward clicks, drags and keys.
public struct LayoutEditorState: Equatable, Sendable {
    public let screens: [EditorScreen]
    /// The screen the toolbar is on, which `applyTemplate` falls back to when
    /// no zone is selected.
    public let toolbarScreenKey: String
    public private(set) var selection: EditorSelection?
    /// Set once Done, Cancel, Return or Esc happened; after that nothing
    /// changes any more.
    public private(set) var outcome: EditorOutcome?

    private var trees: [String: SplitTree]

    /// `layouts` holds the stored layout per screen key; a screen without an
    /// entry starts as a single zone.
    public init(screens: [EditorScreen], layouts: [String: SplitTree], toolbarScreenKey: String) {
        self.screens = screens
        self.toolbarScreenKey = toolbarScreenKey
        var trees: [String: SplitTree] = [:]
        for screen in screens { trees[screen.key] = layouts[screen.key] ?? .zone }
        self.trees = trees
    }

    public var isFinished: Bool { outcome != nil }

    /// The tree being edited for a screen (a single zone for an unknown key).
    public func tree(for screenKey: String) -> SplitTree {
        trees[screenKey] ?? .zone
    }

    public func zones(for screenKey: String) -> [Zone] {
        guard let screen = screen(screenKey) else { return [] }
        return tree(for: screenKey).zones(frame: screen.frame, visibleFrame: screen.visibleFrame)
    }

    public func lines(for screenKey: String) -> [SplitLine] {
        guard let screen = screen(screenKey) else { return [] }
        return tree(for: screenKey).lines(frame: screen.frame, visibleFrame: screen.visibleFrame)
    }

    // MARK: - Selection

    /// Selects the zone under `point` on a screen. A point on no zone (the
    /// menu bar, say) keeps the current selection.
    public mutating func selectZone(at point: CGPoint, onScreen screenKey: String) {
        guard !isFinished, let zone = Zone.hit(at: point, in: zones(for: screenKey)) else { return }
        selection = EditorSelection(screenKey: screenKey, path: zone.path)
    }

    public mutating func clearSelection() {
        guard !isFinished else { return }
        selection = nil
    }

    /// What the selected zone's bar offers; nothing without a selection.
    /// A split is refused where a half would get below the 200 pt floor.
    public var actions: EditorActions {
        guard let selection, let screen = screen(selection.screenKey) else { return .none }
        let tree = self.tree(for: selection.screenKey)
        return EditorActions(
            splitAcross: tree.splitting(at: selection.path, axis: .across, in: screen.frame) != nil,
            splitDown: tree.splitting(at: selection.path, axis: .down, in: screen.frame) != nil,
            merge: tree.merging(at: selection.path) != nil
        )
    }

    // MARK: - Editing

    /// Splits the selected zone in half; the first of the two new zones
    /// becomes the selection. Does nothing when the split is not allowed.
    public mutating func splitSelected(_ axis: SplitAxis) {
        guard !isFinished, let selection, let screen = screen(selection.screenKey),
              let result = tree(for: selection.screenKey).splitting(at: selection.path, axis: axis, in: screen.frame)
        else { return }
        trees[selection.screenKey] = result
        self.selection = EditorSelection(screenKey: selection.screenKey, path: selection.path.appending(.first))
    }

    /// Merges the selected zone with its sibling; the merged zone becomes the
    /// selection. Does nothing for the root.
    public mutating func mergeSelected() {
        guard !isFinished, let selection,
              let result = tree(for: selection.screenKey).merging(at: selection.path),
              let parent = selection.path.parent
        else { return }
        trees[selection.screenKey] = result
        self.selection = EditorSelection(screenKey: selection.screenKey, path: parent)
    }

    /// Drags the line of the split at `path` to where the pointer is. The
    /// model applies the ½ ⅓ ⅔ detent and the 200 pt floor. Does nothing when
    /// there is no such split.
    public mutating func moveLine(onScreen screenKey: String, at path: NodePath, toPointer pointer: CGPoint) {
        guard !isFinished, let screen = screen(screenKey),
              case .split(let split)? = tree(for: screenKey).node(at: path),
              let bounds = Box(screen.frame),
              let box = tree(for: screenKey).box(at: path, in: bounds)
        else { return }
        let extent = box.extent(along: split.axis)
        let start = split.axis == .down ? box.left : box.top
        let position = Double(split.axis == .down ? pointer.x : pointer.y)
        guard let result = tree(for: screenKey).movingLine(at: path, to: (position - start) / extent, in: screen.frame) else { return }
        trees[screenKey] = result
    }

    /// Replaces the layout of the selected zone's screen (the toolbar's
    /// screen when nothing is selected) with a template. The selection is
    /// dropped: its path means nothing in the new tree.
    public mutating func applyTemplate(_ template: SnapTemplate) {
        guard !isFinished else { return }
        let key = selection?.screenKey ?? toolbarScreenKey
        guard trees[key] != nil else { return }
        trees[key] = template.tree
        selection = nil
    }

    // MARK: - Finishing

    /// Done: saves every screen.
    public mutating func done() {
        guard !isFinished else { return }
        var result: [String: SplitTree?] = [:]
        for screen in screens { result[screen.key] = .some(tree(for: screen.key).layout) }
        outcome = .saved(result)
    }

    /// Cancel: discards every screen.
    public mutating func cancel() {
        guard !isFinished else { return }
        outcome = .cancelled
    }

    /// Return saves, Esc discards, every other key is ignored. True when the
    /// key was used.
    @discardableResult
    public mutating func handle(_ key: EditorKey) -> Bool {
        guard !isFinished else { return false }
        switch key {
        case .returnKey: done()
        case .escape: cancel()
        case .other: return false
        }
        return true
    }

    private func screen(_ key: String) -> EditorScreen? {
        screens.first { $0.key == key }
    }
}
