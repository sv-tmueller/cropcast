/// What the app does about window snapping, decided from the setting and the
/// Accessibility permission. Pure: the glue reads the two facts and acts on
/// the answer.
public struct SnapPlan: Sendable, Equatable {
    /// The drag watcher runs (global event monitors exist). Only while the
    /// switch is on and Accessibility is allowed; with the default settings
    /// (off) it never does.
    public let watcherRuns: Bool
    /// The glue re-checks Accessibility every few seconds, to notice a grant
    /// without a relaunch.
    public let pollsForGrant: Bool

    public static func make(isEnabled: Bool, isTrusted: Bool) -> SnapPlan {
        SnapPlan(watcherRuns: isEnabled && isTrusted, pollsForGrant: isEnabled && !isTrusted)
    }

    /// Whether to show the system Accessibility prompt: only when the switch
    /// has just been turned on and the permission is missing. Never at launch
    /// (the setting loaded as on is not a turn-on).
    public static func shouldPrompt(wasEnabled: Bool, isEnabled: Bool, isTrusted: Bool) -> Bool {
        !wasEnabled && isEnabled && !isTrusted
    }
}
