/// The shape of the frame. Named `RegionShape` (not `FrameShape`) so it never
/// clashes with other modules' types, like `RegionPreset`.
///
/// The raw values are stable strings the app can persist.
public enum RegionShape: String, CaseIterable, Sendable {
    /// Exactly 16:9 in `16k x 9k` steps, at least 640x360. The default.
    case sixteenNine = "16:9"
    /// Exactly 4:3 in `4k x 3k` steps, at least 640x480.
    case fourThree = "4:3"
    /// Any width and height in whole points, at least 360 pt per side.
    case free
}

/// The whole-number step of a fixed shape: `width = w * k`, `height = h * k`.
struct FrameRatio: Equatable, Sendable {
    let w: Int
    let h: Int

    static let sixteenNine = FrameRatio(w: 16, h: 9)
    static let fourThree = FrameRatio(w: 4, h: 3)

    /// Smallest `k`: both fixed shapes are at least 640 pt wide
    /// (640x360 for 16:9, 640x480 for 4:3).
    var minK: Int { 640 / w }
}

extension RegionShape {
    /// The step of a fixed shape; nil for `.free`.
    var ratio: FrameRatio? {
        switch self {
        case .sixteenNine: .sixteenNine
        case .fourThree: .fourThree
        case .free: nil
        }
    }
}
