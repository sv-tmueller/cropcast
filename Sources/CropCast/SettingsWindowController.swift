import AppKit
import CropCastCore
import SwiftUI
import WindowSnap

/// State behind the Settings form. Decisions come from `CropCastCore`; this
/// only reads the system and applies results.
@MainActor
final class SettingsModel: ObservableObject {
    @Published private(set) var showInDock: Bool
    @Published private(set) var loginRow: LoginItemRow
    /// Mirrors the lock owned by `SharingController`; only `frameLockDidChange` writes it.
    @Published private(set) var isFrameLocked: Bool
    /// Applies from the next Start Sharing; a running session keeps its rate.
    @Published private(set) var framesPerSecond: Int
    /// Asks the owner of the lock to flip it. The toggle updates when the owner reports back.
    var onSetFrameLock: ((Bool) -> Void)?
    @Published private(set) var snapEnabled = false
    @Published private(set) var snapModifier: SnapModifier = .shift
    @Published private(set) var snapStatus = SnapAccessibilityStatus.make(isEnabled: false, isTrusted: false)
    /// Names of the physical screens that have no layout yet.
    @Published private(set) var screensWithoutLayout: [String] = []
    /// The snapping owner, set by `attach(snap:)`. Absent in the self-test.
    private var snap: SnapController?
    /// Called after the Dock policy changed, so the window can re-front itself.
    var dockDidChange: (() -> Void)?

    private let defaults: UserDefaults
    private let loginItem: any LoginItemService
    /// Why the last flip failed, kept until a status read shows the requested state.
    private var loginNote: LoginItemNote?
    /// Set after a call that did not throw: the wanted state to check the next reads against.
    private var pendingCheck: Bool?
    /// Bumped on every flip, so a delayed re-read of an older flip does nothing.
    private var flipGeneration = 0

    init(defaults: UserDefaults, loginItem: any LoginItemService, isFrameLocked: Bool = false) {
        self.defaults = defaults
        self.loginItem = loginItem
        self.isFrameLocked = isFrameLocked
        showInDock = DockSetting.load(from: defaults)
        framesPerSecond = CaptureFrameRateSetting.load(from: defaults)
        loginRow = LoginItemRow.make(status: loginItem.status, isAppBundle: loginItem.isAppBundle, error: nil)
    }

    func refresh() {
        applyStatus(loginItem.status)
        snap?.recheckAccessibility()
    }

    /// Follows `snap`: its state is shown here and the controls drive it.
    func attach(snap: SnapController) {
        self.snap = snap
        snap.onChange = { [weak self] in self?.snapDidChange() }
        snapDidChange()
    }

    private func snapDidChange() {
        guard let snap else { return }
        snapEnabled = snap.isEnabled
        snapModifier = snap.modifier
        snapStatus = snap.accessibilityStatus
        screensWithoutLayout = snap.screensWithoutLayout
    }

    func setSnapEnabled(_ isOn: Bool) {
        snap?.setEnabled(isOn)
    }

    func setSnapModifier(_ modifier: SnapModifier) {
        snap?.setModifier(modifier)
    }

    func editSnapLayout() {
        snap?.openEditor()
    }

    func openAccessibilitySettings() {
        AccessibilityAccess.openSystemSettings()
    }

    private func applyStatus(_ status: LoginItemStatus) {
        loginNote = LoginItemNote.afterRead(current: loginNote, pendingWantOn: pendingCheck, status: status)
        loginRow = LoginItemRow.make(
            status: status, isAppBundle: loginItem.isAppBundle, error: loginNote?.text)
    }

    func setShowInDock(_ isShown: Bool) {
        DockSetting.save(isShown, to: defaults)
        showInDock = isShown
        DockIcon.apply(isShown: isShown)
        dockDidChange?()
    }

    func setFramesPerSecond(_ value: Int) {
        CaptureFrameRateSetting.save(value, to: defaults)
        framesPerSecond = CaptureFrameRateSetting.load(from: defaults)
    }

    /// Forward only: the lock is saved and applied by `SharingController`.
    func setFrameLocked(_ locked: Bool) {
        onSetFrameLock?(locked)
    }

    /// The lock changed (from the menu or from this window).
    func frameLockDidChange(_ locked: Bool) {
        isFrameLocked = locked
    }

    func setLaunchAtLogin(_ wantOn: Bool) {
        flipGeneration += 1
        let generation = flipGeneration
        loginNote = nil
        pendingCheck = nil
        do {
            switch LoginItemCommand.for(wantOn: wantOn, status: loginItem.status, isAppBundle: loginItem.isAppBundle) {
            case .register:
                try loginItem.register()
                pendingCheck = wantOn
            case .unregister:
                try loginItem.unregister()
                pendingCheck = wantOn
            case .openLoginItems: loginItem.openSystemSettings()
            case .none: break
            }
        } catch {
            let ns = error as NSError
            loginNote = LoginItemNote.failure(
                wantOn: wantOn, domain: ns.domain, code: ns.code, description: ns.localizedDescription)
        }
        refresh()
        // The system can lag behind the call, so read once more shortly after,
        // also after a call that threw: the change may still have taken effect.
        guard pendingCheck != nil || loginNote != nil else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard let self, self.flipGeneration == generation else { return }
            self.refresh()
            // Later reads (window focus) only resolve the note; a change made
            // in System Settings must not read as a failed call.
            self.pendingCheck = nil
        }
    }

    func openLoginItems() {
        loginItem.openSystemSettings()
    }
}

private struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        // A fixed height keeps the window from jumping when the tab changes.
        TabView {
            generalTab
                .tabItem { Text("General") }
            snappingTab
                .tabItem { Text("Snapping") }
            AboutTab()
                .tabItem { Text("About") }
        }
        .frame(width: 420, height: 380)
    }

    private var generalTab: some View {
        Form {
            Section {
                Toggle(
                    "Show in Dock",
                    isOn: Binding(get: { model.showInDock }, set: { model.setShowInDock($0) }))
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(
                        "Launch at login",
                        isOn: Binding(
                            get: { model.loginRow.isOn }, set: { model.setLaunchAtLogin($0) })
                    )
                    .disabled(!model.loginRow.isEnabled)
                    if let note = model.loginRow.note {
                        Text(note).font(.caption).foregroundStyle(.secondary)
                    }
                    if model.loginRow.showsOpenLoginItems {
                        Button("Open Login Items…") { model.openLoginItems() }
                    }
                }
                Toggle(
                    "Lock frame",
                    isOn: Binding(get: { model.isFrameLocked }, set: { model.setFrameLocked($0) }))
                VStack(alignment: .leading, spacing: 4) {
                    Picker(
                        "Frame rate",
                        selection: Binding(
                            get: { model.framesPerSecond }, set: { model.setFramesPerSecond($0) })
                    ) {
                        ForEach(CaptureFrameRateSetting.allowedValues, id: \.self) { value in
                            Text("\(value) fps").tag(value)
                        }
                    }
                    Text("A change applies from the next Start Sharing.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var snappingTab: some View {
        Form {
            Section {
                Toggle(
                    "Snap windows to zones",
                    isOn: Binding(get: { model.snapEnabled }, set: { model.setSnapEnabled($0) }))
                Picker(
                    "Hold while dragging",
                    selection: Binding(
                        get: { model.snapModifier }, set: { model.setSnapModifier($0) })
                ) {
                    ForEach(SnapModifier.allCases, id: \.self) { modifier in
                        Text(snapKeyName(of: modifier)).tag(modifier)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Accessibility")
                    Text(model.snapStatus.text)
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if model.snapStatus.showsOpenSettings {
                        Button("Open Accessibility Settings…") { model.openAccessibilitySettings() }
                    }
                }
            }
            Section {
                Button("Edit layout on screen…") { model.editSnapLayout() }
                    .disabled(!model.snapEnabled)
                ForEach(Array(model.screensWithoutLayout.enumerated()), id: \.offset) { _, name in
                    LabeledContent(name, value: "No layout yet")
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Display name of a snap key in the picker.
private func snapKeyName(of modifier: SnapModifier) -> String {
    switch modifier {
    case .shift: return "Shift"
    case .control: return "Control"
    case .option: return "Option"
    case .command: return "Command"
    }
}

/// Version and the "Support CropCast" part. No update controls until the
/// self-update work lands.
private struct AboutTab: View {
    private let version = AboutInfo.version(
        bundleValue: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString"))
    private let donateURL = AboutInfo.donateURL

    var body: some View {
        Form {
            Section {
                Text("CropCast \(version)")
            }
            if let donateURL {
                Section("Support CropCast") {
                    Text("CropCast is free. If it saves you time, you can buy me a coffee.")
                    // Only opens the page in the default browser; nothing is sent.
                    Button("Donate…") { NSWorkspace.shared.open(donateURL) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Owns the single Settings window, created on first use.
@MainActor
final class SettingsWindowController {
    private let model: SettingsModel
    private var window: NSWindow?
    private var keyObserver: (any NSObjectProtocol)?

    init(
        defaults: UserDefaults = .standard, loginItem: any LoginItemService = LiveLoginItemService(),
        isFrameLocked: Bool = false
    ) {
        model = SettingsModel(defaults: defaults, loginItem: loginItem, isFrameLocked: isFrameLocked)
        model.dockDidChange = { [weak self] in self?.refront() }
    }

    /// Wires the Lock frame toggle: `set` flips the lock, and `frameLockDidChange`
    /// must be called whenever it changed.
    func onSetFrameLock(_ set: @escaping (Bool) -> Void) {
        model.onSetFrameLock = set
    }

    /// Shows and drives the snapping setting of `snap` in the Snapping tab.
    func attach(snap: SnapController) {
        model.attach(snap: snap)
    }

    /// The lock changed elsewhere (the menu) or here; updates the toggle.
    func frameLockDidChange(_ locked: Bool) {
        model.frameLockDidChange(locked)
    }

    /// Opens the window, or brings the existing one to the front.
    func show() {
        model.refresh()
        let window = self.window ?? makeWindow()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(rootView: SettingsView(model: model))
        hosting.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: hosting)
        window.title = "CropCast Settings"
        window.styleMask = [.titled, .closable]
        // A code-created window would be over-released on close under ARC.
        window.isReleasedWhenClosed = false
        window.center()
        keyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.refresh() }
        }
        self.window = window
        return window
    }

    /// Switching to `.accessory` can push the window behind other apps.
    private func refront() {
        DispatchQueue.main.async { [weak self] in
            guard let window = self?.window else { return }
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
        }
    }
}
