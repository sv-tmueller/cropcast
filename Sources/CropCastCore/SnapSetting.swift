import Foundation
import WindowSnap

/// The window snapping settings: whether snapping is on (off by default) and
/// the key held while dragging to show the zones (Shift by default).
public enum SnapSetting {
    /// Literals on purpose: a rename would silently drop the user's choice.
    public static let enabledKey = "CropCast.snapEnabled"
    public static let modifierKey = "CropCast.snapModifier"

    /// Nothing stored yet means off.
    public static func loadEnabled(from defaults: UserDefaults) -> Bool {
        defaults.object(forKey: enabledKey) as? Bool ?? false
    }

    public static func saveEnabled(_ isEnabled: Bool, to defaults: UserDefaults) {
        defaults.set(isEnabled, forKey: enabledKey)
    }

    /// Nothing stored, or a stored value that is no longer a known key, means Shift.
    public static func loadModifier(from defaults: UserDefaults) -> SnapModifier {
        (defaults.string(forKey: modifierKey)).flatMap(SnapModifier.init(rawValue:)) ?? .shift
    }

    public static func saveModifier(_ modifier: SnapModifier, to defaults: UserDefaults) {
        defaults.set(modifier.rawValue, forKey: modifierKey)
    }
}
