#if canImport(AppKit)
import AppKit
import os

/// The on-screen layout editor (design: "Editing (on the screen)").
///
/// `open` covers every screen at once with an editor window showing that
/// screen's layout (a single zone where it has none). Click a zone to select
/// it; its bar offers Split across, Split down and Merge. Drag a line's
/// handle to move the line (½ ⅓ ⅔ detents, 200 pt floor). The one toolbar, on
/// the screen under the pointer, has "Start from…", Cancel and Done. Return
/// or Done saves every screen, Esc or Cancel discards every screen, all other
/// keys are ignored.
///
/// The editor windows are created in `init` (one per connected screen, like
/// the zone overlays), hidden when the editor is closed and never closed, so
/// `windowNumbers` is complete before `open` and a capture filter built from
/// it keeps covering them.
///
/// CropCast is an accessory (menu bar) app, so `open` activates it and makes
/// an editor window key on purpose; without that Return and Esc would go to
/// the app that was in front.
@MainActor
public final class LayoutEditor {
    private static let log = Logger(subsystem: "com.github.sv-tmueller.cropcast", category: "snap")

    /// The persistent key of a display, the key of `open`'s `layouts` and of
    /// its result. The default is only good for a demo; the app passes its
    /// own display identity.
    public var screenKey: (CGDirectDisplayID) -> String = { "display-\($0)" }

    /// Whether a display is the virtual display CropCast shares: the editor
    /// does not open on it.
    public var isVirtualDisplay: (CGDirectDisplayID) -> Bool = { _ in false }

    public private(set) var isOpen = false

    /// Window numbers of the editor windows, one per screen, created in
    /// `init` and never closed. The list only grows: a screen connected later
    /// gets its window when the screen parameters change; re-read it, or
    /// exclude by application, after a screen change. Needs `NSApplication`
    /// to exist, like any window.
    public var windowNumbers: [Int] { order.compactMap { windows[$0]?.windowNumber } }

    private var windows: [UInt32: EditorWindow] = [:]
    private var order: [UInt32] = []
    /// While open: the display each editor window is showing, and its key.
    private var shown: [(display: UInt32, key: String, name: String)] = []
    /// The app that was in front when the editor opened (never CropCast
    /// itself), brought back when it closes.
    private var previousApp: NSRunningApplication?
    private var state: LayoutEditorState?
    private var completion: (([String: SplitTree?]?) -> Void)?
    private var screenObserver: NSObjectProtocol?

    public init() {
        prepareWindows()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.prepareWindows() }
        }
    }

    /// Opens the editor on every screen and calls `completion` once: with the
    /// layout of every screen keyed by `screenKey` (a screen left as a single
    /// zone maps to nil, "no layout") on Done or Return, or with nil on
    /// Cancel or Esc.
    ///
    /// `layouts` holds the stored layout per screen key; a screen without an
    /// entry starts as a single zone. The result holds only the screens shown
    /// when the editor opened (a key missing from it means "unchanged"); of
    /// two displays with the same key only the first is shown. Returns false, without calling
    /// `completion`, when the editor is already open or there is no screen.
    @discardableResult
    public func open(layouts: [String: SplitTree], completion: @escaping ([String: SplitTree?]?) -> Void) -> Bool {
        guard !isOpen, let primary = NSScreen.screens.first else { return false }
        let primaryHeight = Double(primary.frame.height)
        prepareWindows()

        var screens: [EditorScreen] = []
        var appKitFrames: [CGRect] = []
        var displays: [(display: UInt32, key: String, name: String)] = []
        for screen in NSScreen.screens {
            guard let id = Self.displayID(of: screen), !isVirtualDisplay(id) else { continue }
            let key = screenKey(id)
            // One canvas and one toolbar per key.
            guard !screens.contains(where: { $0.key == key }) else { continue }
            screens.append(EditorScreen(
                key: key,
                frame: GlobalSpace.flip(screen.frame, primaryHeight: primaryHeight),
                visibleFrame: GlobalSpace.flip(screen.visibleFrame, primaryHeight: primaryHeight)
            ))
            appKitFrames.append(screen.frame)
            displays.append((id, key, screen.localizedName))
        }
        guard !screens.isEmpty else { return false }

        let pointer = GlobalSpace.flip(NSEvent.mouseLocation, primaryHeight: primaryHeight)
        let toolbarIndex = GlobalSpace.screenIndex(containing: pointer, in: screens.map(\.frame)) ?? 0
        state = LayoutEditorState(screens: screens, layouts: layouts, toolbarScreenKey: screens[toolbarIndex].key)
        shown = displays
        self.completion = completion
        isOpen = true

        for (index, entry) in displays.enumerated() {
            guard let window = windows[entry.display] else { continue }
            window.setFrame(appKitFrames[index], display: false)
            window.canvas.editor = self
        }
        refresh()

        // Accessory apps are not active and have no key window: activate on
        // purpose and make the toolbar's window key so Return and Esc arrive.
        let front = NSWorkspace.shared.frontmostApplication
        previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
        NSApp.activate()
        for entry in displays { windows[entry.display]?.orderFrontRegardless() }
        let keyDisplay = displays[toolbarIndex].display
        makeKey(keyDisplay)
        // Activation is asynchronous; if the window is still not key a turn
        // later, ask again.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isOpen, let window = self.windows[keyDisplay], !window.isKeyWindow else { return }
                NSApp.activate()
                self.makeKey(keyDisplay)
            }
        }
        Self.log.notice("layout editor opened on \(screens.count, privacy: .public) screens")
        return true
    }

    /// Closes the editor as if Cancel was pressed: `completion` gets nil.
    public func cancel() {
        edit { $0.cancel() }
    }

    // MARK: - Called by the editor views

    func select(onScreen key: String, at point: CGPoint) {
        edit { $0.selectZone(at: point, onScreen: key) }
    }

    func moveLine(onScreen key: String, at path: NodePath, toPointer point: CGPoint) {
        edit { $0.moveLine(onScreen: key, at: path, toPointer: point) }
    }

    func splitSelected(_ axis: SplitAxis) {
        edit { $0.splitSelected(axis) }
    }

    func mergeSelected() {
        edit { $0.mergeSelected() }
    }

    func applyTemplate(_ template: SnapTemplate) {
        edit { $0.applyTemplate(template) }
    }

    func doneFromUI() {
        edit { $0.done() }
    }

    func cancelFromUI() {
        edit { $0.cancel() }
    }

    func handle(_ key: EditorKey) {
        edit { $0.handle(key) }
    }

    // MARK: - State

    private func edit(_ change: (inout LayoutEditorState) -> Void) {
        guard var current = state else { return }
        change(&current)
        state = current
        if let outcome = current.outcome {
            finish(outcome)
        } else {
            refresh()
        }
    }

    private func refresh() {
        guard let state else { return }
        for entry in shown {
            windows[entry.display]?.canvas.update(
                state: state, screenKey: entry.key, screenName: entry.name,
                showsToolbar: entry.key == state.toolbarScreenKey
            )
        }
        // A bar's control may have been used: keys belong to the canvas.
        if let keyWindow = NSApp.keyWindow as? EditorWindow {
            keyWindow.makeFirstResponder(keyWindow.canvas)
        }
    }

    private func finish(_ outcome: EditorOutcome) {
        let completion = self.completion
        self.completion = nil
        state = nil
        isOpen = false
        shown = []
        for window in windows.values where window.isVisible { window.orderOut(nil) }
        // Hand keyboard focus back to the app that was in front.
        _ = previousApp?.activate()
        previousApp = nil
        let result: [String: SplitTree?]?
        switch outcome {
        case .saved(let layouts):
            result = layouts
            Self.log.notice("layout editor saved \(layouts.count, privacy: .public) screens")
        case .cancelled:
            result = nil
            Self.log.notice("layout editor cancelled")
        }
        completion?(result)
    }

    private func makeKey(_ display: UInt32) {
        guard let window = windows[display] else { return }
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(window.canvas)
    }

    // MARK: - Windows

    /// Creates the window of every screen that has none yet. Windows of
    /// screens that went away stay, hidden.
    private func prepareWindows() {
        for screen in NSScreen.screens {
            guard let id = Self.displayID(of: screen), windows[id] == nil else { continue }
            windows[id] = EditorWindow()
            order.append(id)
        }
    }

    private static func displayID(of screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
#endif
