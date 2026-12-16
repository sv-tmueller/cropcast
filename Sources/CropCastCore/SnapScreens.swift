import WindowSnap

/// A connected screen as the glue describes it to the snap logic.
public struct SnapScreen: Sendable, Equatable {
    /// The `CGDirectDisplayID`.
    public var id: UInt32
    /// The persistent display key (`DisplayIdentity` style) layouts are stored under.
    public var key: String
    /// `NSScreen.localizedName`.
    public var name: String
    /// CropCast's own virtual display: never gets zones or an editor.
    public var isVirtual: Bool

    public init(id: UInt32, key: String, name: String, isVirtual: Bool) {
        self.id = id
        self.key = key
        self.name = name
        self.isVirtual = isVirtual
    }
}

public enum SnapScreens {
    /// The watcher's layouts: each physical screen's stored layout by display
    /// id. A screen without one, the virtual display, and layouts stored for a
    /// screen that is not connected are left out.
    public static func watcherLayouts(
        stored: [String: SplitTree], screens: [SnapScreen]
    ) -> [UInt32: SplitTree] {
        var layouts: [UInt32: SplitTree] = [:]
        for screen in screens where !screen.isVirtual {
            if let tree = stored[screen.key] { layouts[screen.id] = tree }
        }
        return layouts
    }

    /// The names of the physical screens that have no stored layout, in screen
    /// order: the Snapping tab shows "No layout yet" for each.
    public static func namesWithoutLayout(
        stored: [String: SplitTree], screens: [SnapScreen]
    ) -> [String] {
        screens.filter { !$0.isVirtual && stored[$0.key] == nil }.map(\.name)
    }
}
