import Foundation

/// The "Start from…" layouts of the editor. Picking one replaces the layout
/// being edited.
public enum SnapTemplate: CaseIterable, Sendable {
    /// Two equal columns.
    case halves
    /// Three equal columns.
    case thirds
    /// A quarter, a half and a quarter.
    case oneTwoOne
    /// Back to a single zone, which means no layout.
    case clear

    public var tree: SplitTree {
        switch self {
        case .halves:
            return Self.columns(1.0 / 2.0, .zone)
        case .thirds:
            return Self.columns(1.0 / 3.0, Self.columns(1.0 / 2.0, .zone))
        case .oneTwoOne:
            return Self.columns(1.0 / 4.0, Self.columns(2.0 / 3.0, .zone))
        case .clear:
            return .zone
        }
    }

    /// A zone on the left taking `fraction` of the width, then `rest` on the right.
    private static func columns(_ fraction: Double, _ rest: SplitTree) -> SplitTree {
        .split(Split(axis: .down, fraction: fraction, first: .zone, second: rest))
    }
}
