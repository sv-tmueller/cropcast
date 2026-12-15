import Foundation
import WindowSnap

/// Each screen's snap layout, stored as one JSON map from display key to
/// `SplitTree` in UserDefaults. A screen with no entry has no zones.
///
/// The key is the plain string RegionFrame's `DisplayIdentity.key(for:)`
/// produces; this type does not know how it is made.
public struct SnapLayoutStore {
    /// Literal on purpose: a rename would silently drop the user's layouts.
    public static let key = "CropCast.snapLayouts"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func layout(for displayKey: String) -> SplitTree? {
        allLayouts()[displayKey]
    }

    /// Every stored layout. Corrupt or undecodable data reads as none; it is
    /// left in place until the next save replaces it.
    public func allLayouts() -> [String: SplitTree] {
        guard let data = defaults.data(forKey: Self.key),
              let layouts = try? JSONDecoder().decode([String: SplitTree].self, from: data)
        else { return [:] }
        return layouts
    }

    /// Saves `tree` for the screen. Nil, or a tree that is a single zone
    /// (which means "no layout"), removes the entry instead.
    public func set(_ tree: SplitTree?, for displayKey: String) {
        apply([displayKey: tree])
    }

    /// Saves the editor's result: each key is saved, or removed for nil or a
    /// single zone. Keys not in `result` (a screen that is unplugged right
    /// now) are left alone. An empty result writes nothing.
    public func apply(_ result: [String: SplitTree?]) {
        guard !result.isEmpty else { return }
        var layouts = allLayouts()
        for (displayKey, tree) in result {
            layouts[displayKey] = tree?.layout
        }
        save(layouts)
    }

    private func save(_ layouts: [String: SplitTree]) {
        guard !layouts.isEmpty else {
            defaults.removeObject(forKey: Self.key)
            return
        }
        guard let data = try? JSONEncoder().encode(layouts) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
