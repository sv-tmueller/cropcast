/// The Accessibility row of the Snapping tab: its text, and whether the
/// "Open Accessibility Settings…" button shows.
public struct SnapAccessibilityStatus: Sendable, Equatable {
    public let text: String
    public let showsOpenSettings: Bool

    /// Not allowed while snapping is off is not a problem yet, so it says when
    /// the permission will be asked for instead of offering the button.
    public static func make(isEnabled: Bool, isTrusted: Bool) -> SnapAccessibilityStatus {
        if isTrusted {
            return SnapAccessibilityStatus(text: "Allowed", showsOpenSettings: false)
        }
        if isEnabled {
            return SnapAccessibilityStatus(
                text: "Not allowed. Turn on CropCast under Privacy & Security > Accessibility; snapping starts by itself.",
                showsOpenSettings: true)
        }
        return SnapAccessibilityStatus(
            text: "Not allowed. CropCast asks when you turn on snapping.", showsOpenSettings: false)
    }
}
