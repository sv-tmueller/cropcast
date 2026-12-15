#if canImport(AppKit)
import AppKit
import ApplicationServices

/// A window of another app, reached through the Accessibility API. Positions
/// and sizes are in AX space (top-left origin of the primary screen, y down).
struct AXWindow: SnapWindow {
    let element: AXUIElement

    /// The window's `AXPosition`, nil when it cannot be read.
    var position: CGPoint? {
        AX.point(element, "AXPosition")
    }

    var size: CGSize? {
        AX.size(element, "AXSize")
    }

    /// Position and size can both be written. A window that cannot be moved
    /// (some apps' panels) is never tracked.
    var isMovable: Bool {
        AX.isSettable(element, "AXPosition") && AX.isSettable(element, "AXSize")
    }

    func setPosition(_ point: CGPoint) {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return }
        AXUIElementSetAttributeValue(element, "AXPosition" as CFString, value)
    }

    func setSize(_ size: CGSize) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(element, "AXSize" as CFString, value)
    }

    func readSize() -> CGSize? { size }
}

/// A window found under the pointer, with what the never-snap rule needs.
struct AXWindowHit {
    let window: AXWindow
    let pid: pid_t
    let isFullScreen: Bool
    /// `AXRole` and `AXSubrole` from the element under the pointer up to the window.
    let roles: [String]
}

enum AX {
    /// How long one Accessibility call may block on an unresponsive app.
    static let timeout: Float = 0.5

    /// Only used from the main thread by the watcher.
    nonisolated(unsafe) private static let systemWide: AXUIElement = {
        let element = AXUIElementCreateSystemWide()
        // On the system-wide element this sets the timeout for every call.
        AXUIElementSetMessagingTimeout(element, timeout)
        return element
    }()

    /// The window under `point` (AX space): the element there, walked up to
    /// its `AXWindow`. Nil when there is none, e.g. over the menu bar or the
    /// desktop, or when Accessibility is not granted.
    static func window(at point: CGPoint) -> AXWindowHit? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &hit) == .success,
              var current = hit else { return nil }
        var roles: [String] = []
        // A window is a few levels above any element; the bound guards against cycles.
        for _ in 0..<16 {
            let role = string(current, "AXRole")
            if let role { roles.append(role) }
            if let subrole = string(current, "AXSubrole") { roles.append(subrole) }
            if role == "AXWindow" {
                var pid: pid_t = 0
                guard AXUIElementGetPid(current, &pid) == .success else { return nil }
                let fullScreen = (attribute(current, "AXFullScreen") as? NSNumber)?.boolValue ?? false
                return AXWindowHit(window: AXWindow(element: current), pid: pid, isFullScreen: fullScreen, roles: roles)
            }
            guard let parent = attribute(current, "AXParent"), CFGetTypeID(parent) == AXUIElementGetTypeID() else { return nil }
            // The type id was just checked.
            current = parent as! AXUIElement
        }
        return nil
    }

    fileprivate static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    fileprivate static func isSettable(_ element: AXUIElement, _ name: String) -> Bool {
        var settable: DarwinBoolean = false
        guard AXUIElementIsAttributeSettable(element, name as CFString, &settable) == .success else { return false }
        return settable.boolValue
    }

    fileprivate static func point(_ element: AXUIElement, _ name: String) -> CGPoint? {
        guard let axValue = axValue(element, name, .cgPoint) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(axValue, .cgPoint, &point) ? point : nil
    }

    fileprivate static func size(_ element: AXUIElement, _ name: String) -> CGSize? {
        guard let axValue = axValue(element, name, .cgSize) else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(axValue, .cgSize, &size) ? size : nil
    }

    private static func axValue(_ element: AXUIElement, _ name: String, _ type: AXValueType) -> AXValue? {
        guard let raw = attribute(element, name), CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        // The type id was just checked.
        let value = raw as! AXValue
        return AXValueGetType(value) == type ? value : nil
    }
}
#endif
