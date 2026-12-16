import AppKit
import ApplicationServices
import CropCastCore
import WindowSnap
import os

/// The Accessibility permission, behind closures so the real calls live in one place.
struct AccessibilityAccess: Sendable {
    /// `AXIsProcessTrusted()`: a plain check, never a prompt.
    var isTrusted: @Sendable () -> Bool
    /// `AXIsProcessTrustedWithOptions` with the system prompt.
    var prompt: @Sendable () -> Void

    static let live = AccessibilityAccess(
        isTrusted: { AXIsProcessTrusted() },
        prompt: {
            // The value of `kAXTrustedCheckOptionPrompt`; the global itself is not
            // concurrency-safe to read in Swift 6.
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        })

    static func openSystemSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(url)
    }
}

/// Starts and stops window snapping from `SnapSetting`: owns the drag watcher
/// and the layout editor, feeds them the stored layouts and runs the
/// Accessibility flow. The decisions are in `CropCastCore` (`SnapPlan`,
/// `SnapScreens`, `SnapAccessibilityStatus`); this only reads the system and
/// applies them.
///
/// With snapping off (the default) nothing exists: no watcher, no editor
/// windows, no event monitors, no timer, no prompt.
@MainActor
final class SnapController {
    private static let log = Logger(subsystem: "com.github.sv-tmueller.cropcast", category: "snap")
    private static let pollInterval = Duration.seconds(3)

    private let defaults: UserDefaults
    private let store: SnapLayoutStore
    private let access: AccessibilityAccess
    private let isVirtualDisplay: (CGDirectDisplayID) -> Bool
    /// Created the first time snapping is on (their overlay windows exist from
    /// then on, hidden between uses), never while it is off.
    private var watcher: SnapWatcher?
    private var editor: LayoutEditor?
    private var pollTask: Task<Void, Never>?
    private var screenObserver: (any NSObjectProtocol)?
    private var isTrusted: Bool

    private(set) var isEnabled: Bool
    private(set) var modifier: SnapModifier
    /// Called after anything the Snapping tab shows changed.
    var onChange: (@MainActor () -> Void)?

    init(
        defaults: UserDefaults = .standard, access: AccessibilityAccess = .live,
        isVirtualDisplay: @escaping (CGDirectDisplayID) -> Bool
    ) {
        self.defaults = defaults
        store = SnapLayoutStore(defaults: defaults)
        self.access = access
        self.isVirtualDisplay = isVirtualDisplay
        isEnabled = SnapSetting.loadEnabled(from: defaults)
        modifier = SnapSetting.loadModifier(from: defaults)
        isTrusted = access.isTrusted()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.screensDidChange() }
        }
    }

    // MARK: What the Snapping tab shows

    var accessibilityStatus: SnapAccessibilityStatus {
        .make(isEnabled: isEnabled, isTrusted: isTrusted)
    }

    /// The physical screens that have no layout yet.
    var screensWithoutLayout: [String] {
        SnapScreens.namesWithoutLayout(stored: store.allLayouts(), screens: screens())
    }

    // MARK: Commands

    /// Applies the stored setting at launch. Never prompts.
    func start() {
        apply()
    }

    func setEnabled(_ isOn: Bool) {
        let wasEnabled = isEnabled
        guard isOn != wasEnabled else { return }
        isEnabled = isOn
        SnapSetting.saveEnabled(isOn, to: defaults)
        isTrusted = access.isTrusted()
        if SnapPlan.shouldPrompt(wasEnabled: wasEnabled, isEnabled: isOn, isTrusted: isTrusted) {
            access.prompt()
        }
        if !isOn { cancelEditor() }
        apply()
    }

    /// Takes effect at the next drag, without a relaunch.
    func setModifier(_ newModifier: SnapModifier) {
        modifier = newModifier
        SnapSetting.saveModifier(newModifier, to: defaults)
        watcher?.modifier = newModifier
        onChange?()
    }

    /// Re-reads the Accessibility permission (Settings became key, or the poll
    /// fired) and starts the watcher once it was granted.
    func recheckAccessibility() {
        let trusted = access.isTrusted()
        guard trusted != isTrusted else { return }
        isTrusted = trusted
        apply()
    }

    /// Opens the editor on every physical screen with the stored layouts; Done
    /// saves, Cancel changes nothing. Does nothing while snapping is off or
    /// the editor is already open.
    func openEditor() {
        guard isEnabled else { return }
        makeWindowsIfNeeded()
        guard let editor, !editor.isOpen else { return }
        editor.open(layouts: store.allLayouts()) { [weak self] result in
            guard let self, let result else { return }
            self.store.apply(result)
            self.refreshLayouts()
            self.onChange?()
        }
    }

    // MARK: Applying the plan

    private func apply() {
        let plan = SnapPlan.make(isEnabled: isEnabled, isTrusted: isTrusted)
        if isEnabled { makeWindowsIfNeeded() }
        if plan.watcherRuns {
            watcher?.start(layouts: watcherLayouts(), modifier: modifier)
        } else {
            watcher?.stop()
        }
        setPolling(plan.pollsForGrant)
        Self.log.notice(
            "snapping enabled \(self.isEnabled, privacy: .public), accessibility \(self.isTrusted, privacy: .public), watcher running \(plan.watcherRuns, privacy: .public)")
        onChange?()
    }

    private func makeWindowsIfNeeded() {
        guard watcher == nil else { return }
        let watcher = SnapWatcher()
        watcher.isVirtualDisplay = isVirtualDisplay
        let editor = LayoutEditor()
        editor.screenKey = { displayKey($0) }
        editor.isVirtualDisplay = isVirtualDisplay
        self.watcher = watcher
        self.editor = editor
    }

    private func setPolling(_ polls: Bool) {
        if !polls {
            pollTask?.cancel()
            pollTask = nil
            return
        }
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.pollInterval)
                guard !Task.isCancelled else { return }
                self?.recheckAccessibility()
            }
        }
    }

    /// The watcher follows the screens; an open editor does not re-layout, so
    /// it is cancelled.
    private func screensDidChange() {
        cancelEditor()
        refreshLayouts()
        onChange?()
    }

    private func cancelEditor() {
        if let editor, editor.isOpen { editor.cancel() }
    }

    private func refreshLayouts() {
        watcher?.layouts = watcherLayouts()
    }

    private func watcherLayouts() -> [CGDirectDisplayID: SplitTree] {
        SnapScreens.watcherLayouts(stored: store.allLayouts(), screens: screens())
    }

    private func screens() -> [SnapScreen] {
        NSScreen.screens.compactMap { screen in
            guard let id = screen.displayID else { return nil }
            return SnapScreen(
                id: id, key: displayKey(id), name: screen.localizedName, isVirtual: isVirtualDisplay(id))
        }
    }
}
