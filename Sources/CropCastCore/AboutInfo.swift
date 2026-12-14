import Foundation

/// What the About tab shows: the version text and whether the "Support
/// CropCast" part (the Donate… button) is visible.
public enum AboutInfo {
    /// The one place the donation page is set. Empty hides the Donate… button
    /// and its text, so the tabs can ship before the owner chooses a provider.
    public static let donateURLString = ""

    /// Shown when the app does not run from a bundle (`swift run`).
    public static let developmentVersion = "development"

    /// The URL to open for Donate…, or nil while the part must stay hidden.
    public static var donateURL: URL? { donateURL(from: donateURLString) }

    /// Only a web address with a host counts, so Donate… cannot open a file,
    /// a script or another app, and never leads nowhere.
    public static func donateURL(from string: String) -> URL? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
            let components = URLComponents(string: trimmed),
            let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
            let host = components.host, !host.isEmpty
        else { return nil }
        return components.url
    }

    /// `CFBundleShortVersionString` as read from the bundle's info dictionary;
    /// nothing, a blank value or a value of the wrong type means "development".
    public static func version(bundleValue: Any?) -> String {
        guard let value = (bundleValue as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
            !value.isEmpty
        else { return developmentVersion }
        return value
    }
}
