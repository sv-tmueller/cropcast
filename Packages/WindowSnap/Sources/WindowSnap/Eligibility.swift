import Foundation

/// What the watcher learned about the window under the pointer at mouse-down.
struct SnapWindowFacts: Equatable, Sendable {
    /// The owning app's process id.
    var pid: Int32
    /// The window is in macOS full-screen (`AXFullScreen`).
    var isFullScreen: Bool
    /// The `AXRole` and `AXSubrole` of every element from the one under the
    /// pointer up to the window, so a sheet shows up whether the pointer was
    /// on the sheet or the window carries the sheet subrole.
    var roles: [String]
    /// The window is mostly on the display CropCast created for sharing.
    var onVirtualDisplay: Bool
    /// `AXPosition` can be written. Only the position has to be: a window
    /// that cannot be resized keeps its size and is anchored at the zone's
    /// top-left inset (see `WindowMover`).
    var positionSettable: Bool
}

/// The never-snap rule as a predicate over plain inputs.
enum SnapEligibility {
    static let sheetRole = "AXSheet"

    /// False for full-screen windows, sheets, CropCast's own windows (by pid),
    /// windows on the virtual display and windows that cannot be moved.
    static func canSnap(_ window: SnapWindowFacts, ownPID: Int32) -> Bool {
        window.positionSettable
            && !window.isFullScreen
            && !window.onVirtualDisplay
            && window.pid != ownPID
            && !window.roles.contains(sheetRole)
    }
}
