import Foundation

/// The key held while dragging to show the zones. The app stores the raw value.
public enum SnapModifier: String, CaseIterable, Codable, Sendable {
    case shift
    case control
    case option
    case command
}
