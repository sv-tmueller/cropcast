#if canImport(AppKit)
import AppKit
import ApplicationServices
import os

/// Watches window drags of other apps and snaps the dropped window to a zone.
///
/// While the left mouse is down on a window of another app and that window
/// moves (a drag), holding the snap key shows the zones of the screen under
/// the pointer; releasing the key hides them; dropping while they are shown
/// moves the window into the zone under the pointer. It only observes events
/// (global `NSEvent` monitors), never blocks or changes them, and without the
/// key held it does nothing visible.
///
/// Needs the Accessibility permission, which the watcher never asks for: the
/// caller does (`AXIsProcessTrustedWithOptions`). Without it nothing snaps.
@MainActor
public final class SnapWatcher {
    private static let log = Logger(subsystem: "com.github.sv-tmueller.cropcast", category: "snap")

    /// The layout per display (`CGDirectDisplayID`). A display without an
    /// entry, or with a single zone, has no zones. May be changed while running.
    public var layouts: [CGDirectDisplayID: SplitTree] = [:]

    /// The key to hold while dragging. May be changed while running.
    public var modifier: SnapModifier = .shift

    /// Whether a display is the virtual display CropCast shares: windows on
    /// it are never snapped and it never shows zones. Asked at each drag.
    public var isVirtualDisplay: (CGDirectDisplayID) -> Bool = { _ in false }

    /// Called after a window was snapped, with the display of the zone and the
    /// frame the window was asked for (AX space, top-left origin).
    public var didSnap: ((CGDirectDisplayID, CGRect) -> Void)?

    public private(set) var isRunning = false

    /// Window numbers of the zone overlay panels, one per screen. The panels
    /// are created in `init` (before `start`), hidden between drags and never
    /// closed, so these stay valid for a capture filter for the watcher's
    /// whole life. When a screen connects, its panel is created at that
    /// moment and its number is added; the list only grows, so a filter built
    /// earlier covers every screen that was connected then.
    public var windowNumbers: [Int] { overlays.windowNumbers }

    private let overlays = ZoneOverlays()
    private var rule = SnapDragRule()
    private var tracked: AXWindow?
    private var monitors: [Any] = []
    private var screenObserver: NSObjectProtocol?

    /// Creates the overlay panel of every connected screen, so `windowNumbers`
    /// is complete before `start`, and keeps doing so for screens connected
    /// later. Needs `NSApplication` to exist, like any window.
    public init() {
        overlays.prepare(displayIDs: snapshot().entries.map { $0.screen.id })
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.overlays.prepare(displayIDs: self.snapshot().entries.map { $0.screen.id })
            }
        }
    }

    /// Starts watching. Does nothing when already running (use `layouts` and
    /// `modifier` to change them meanwhile).
    public func start(layouts: [CGDirectDisplayID: SplitTree], modifier: SnapModifier = .shift) {
        self.layouts = layouts
        self.modifier = modifier
        guard !isRunning else { return }
        isRunning = true
        rule = SnapDragRule()
        tracked = nil

        monitors.append(contentsOf: [
            NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                let flags = event.modifierFlags
                MainActor.assumeIsolated { self?.mouseDown(flags: flags) }
            },
            NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDragged) { [weak self] event in
                let flags = event.modifierFlags
                MainActor.assumeIsolated { self?.mouseDragged(flags: flags) }
            },
            NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
                let flags = event.modifierFlags
                MainActor.assumeIsolated { self?.mouseUp(flags: flags) }
            },
            NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
                let flags = event.modifierFlags
                MainActor.assumeIsolated { self?.flagsChanged(flags: flags) }
            },
        ].compactMap { $0 })
        Self.log.notice("snap watcher started, accessibility granted: \(AXIsProcessTrusted(), privacy: .public)")
    }

    /// Stops watching and hides the zones. The overlay panels stay alive.
    public func stop() {
        guard isRunning else { return }
        isRunning = false
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
        monitors = []
        overlays.hideAll()
        rule = SnapDragRule()
        tracked = nil
        Self.log.notice("snap watcher stopped")
    }

    // MARK: - Events

    private func mouseDown(flags: NSEvent.ModifierFlags) {
        rule.keyChanged(held: isHeld(flags))
        tracked = nil
        guard let hit = AX.window(at: pointerInAXSpace()),
              let position = hit.window.position, let size = hit.window.size else {
            rule.mouseDown(windowPosition: nil, windowSize: nil)
            return
        }
        let screens = snapshot().entries.map { $0.screen }
        let windowFrame = CGRect(origin: position, size: size)
        let onVirtualDisplay = GlobalSpace.screenIndex(forWindow: windowFrame, in: screens.map(\.frame))
            .map { screens[$0].isVirtual } ?? false
        let facts = SnapWindowFacts(
            pid: hit.pid, isFullScreen: hit.isFullScreen, roles: hit.roles,
            onVirtualDisplay: onVirtualDisplay, positionSettable: hit.window.isPositionSettable
        )
        guard SnapEligibility.canSnap(facts, ownPID: ProcessInfo.processInfo.processIdentifier) else {
            rule.mouseDown(windowPosition: nil, windowSize: nil)
            return
        }
        tracked = hit.window
        rule.mouseDown(windowPosition: position, windowSize: size)
    }

    private func mouseDragged(flags: NSEvent.ModifierFlags) {
        rule.keyChanged(held: isHeld(flags))
        if rule.needsWindowPosition || rule.needsWindowSize {
            // Position until the drag is decided; size until the mouse goes
            // up, so a resize (which moves the position too) is never a drag.
            rule.mouseDragged(
                windowPosition: rule.needsWindowPosition ? tracked?.position : nil,
                windowSize: rule.needsWindowSize ? tracked?.size : nil
            )
        }
        refreshOverlay()
    }

    private func flagsChanged(flags: NSEvent.ModifierFlags) {
        rule.keyChanged(held: isHeld(flags))
        refreshOverlay()
    }

    private func mouseUp(flags: NSEvent.ModifierFlags) {
        rule.keyChanged(held: isHeld(flags))
        let window = tracked
        tracked = nil
        let target = currentTarget()
        let shouldSnap = rule.mouseUp()
        overlays.hideAll()
        guard shouldSnap, let window, let target, let zone = target.hovered else { return }
        guard let frame = WindowMover.snap(window, to: zone.rect) else {
            Self.log.error("snap skipped: unusable zone")
            return
        }
        let displayID = target.displayID
        Self.log.notice("snapped a window to zone on display \(displayID, privacy: .public)")
        didSnap?(displayID, frame)
    }

    // MARK: - Overlay

    private func refreshOverlay() {
        guard rule.showsZones, let target = currentTarget() else {
            overlays.hideAll()
            return
        }
        overlays.show(
            target: target.target, displayID: target.displayID,
            axFrame: target.axFrame, appKitFrame: target.appKitFrame
        )
    }

    private struct ResolvedTarget {
        var target: SnapTarget
        var displayID: CGDirectDisplayID
        var axFrame: CGRect
        var appKitFrame: CGRect
        var hovered: Zone? { target.hovered }
    }

    private func currentTarget() -> ResolvedTarget? {
        let snap = snapshot()
        guard let target = ZonePicker.target(at: pointerInAXSpace(), screens: snap.entries.map { $0.screen }) else { return nil }
        let entry = snap.entries[target.screenIndex]
        return ResolvedTarget(target: target, displayID: entry.screen.id, axFrame: entry.screen.frame, appKitFrame: entry.appKitFrame)
    }

    // MARK: - Screens and pointer

    private struct Snapshot {
        var primaryHeight = 0.0
        var entries: [(screen: SnapScreen, appKitFrame: CGRect)] = []
    }

    /// The screens in AX space with their layouts, read fresh at each event
    /// (screens come and go and layouts change while running).
    private func snapshot() -> Snapshot {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return Snapshot() }
        var result = Snapshot(primaryHeight: Double(primary.frame.height))
        for screen in screens {
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { continue }
            let snapScreen = SnapScreen(
                id: id,
                frame: GlobalSpace.flip(screen.frame, primaryHeight: result.primaryHeight),
                visibleFrame: GlobalSpace.flip(screen.visibleFrame, primaryHeight: result.primaryHeight),
                layout: layouts[id],
                isVirtual: isVirtualDisplay(id)
            )
            result.entries.append((snapScreen, screen.frame))
        }
        return result
    }

    private func pointerInAXSpace() -> CGPoint {
        let height = NSScreen.screens.first.map { Double($0.frame.height) } ?? 0
        return GlobalSpace.flip(NSEvent.mouseLocation, primaryHeight: height)
    }

    private func isHeld(_ flags: NSEvent.ModifierFlags) -> Bool {
        switch modifier {
        case .shift: flags.contains(.shift)
        case .control: flags.contains(.control)
        case .option: flags.contains(.option)
        case .command: flags.contains(.command)
        }
    }
}
#endif
