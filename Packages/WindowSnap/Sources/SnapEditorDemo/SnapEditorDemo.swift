import Foundation
#if canImport(AppKit)
import AppKit
import WindowSnap

/// Manual verification demo for the WindowSnap layout editor.
///
/// Opens the editor on every screen at once and, when it ends, prints the
/// result as JSON: an object from screen key (`display-<id>`) to its layout,
/// `null` for a screen left as a single zone; or just `null` after Cancel or
/// Esc. The first screen starts with a Halves layout, the others with none
/// (a single zone); `--empty` starts every screen as a single zone.
/// `--seconds N` cancels after N seconds. Prints the editor window numbers.
@main
@MainActor
struct SnapEditorDemo {
    struct Options {
        var empty = false
        var seconds: Int?
    }

    static let usage = "usage: snap-editor-demo [--empty] [--seconds N]"

    static func parse(_ arguments: [String]) -> Options? {
        var options = Options()
        var iterator = arguments.makeIterator()
        while let argument = iterator.next() {
            switch argument {
            case "--empty":
                options.empty = true
            case "--seconds":
                guard let value = iterator.next().flatMap({ Int($0) }), value > 0 else { return nil }
                options.seconds = value
            default:
                return nil
            }
        }
        return options
    }

    static func main() {
        setvbuf(stdout, nil, _IOLBF, 0)
        guard let options = parse(Array(CommandLine.arguments.dropFirst())) else {
            FileHandle.standardError.write(Data((usage + "\n").utf8))
            exit(2)
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        let editor = LayoutEditor()
        editor.screenKey = { "display-\($0)" }
        print("windowNumbers: \(editor.windowNumbers)")

        var layouts: [String: SplitTree] = [:]
        for (index, screen) in NSScreen.screens.enumerated() {
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { continue }
            let withLayout = index == 0 && !options.empty
            if withLayout { layouts["display-\(id)"] = SnapTemplate.halves.tree }
            print("display-\(id) frame=\(screen.frame) layout=\(withLayout ? "halves" : "none")")
        }

        let opened = editor.open(layouts: layouts) { result in
            print(json(of: result))
            exit(0)
        }
        guard opened else {
            print("could not open the editor")
            exit(1)
        }
        print("Return or Done prints every screen's layout, Esc or Cancel prints null")

        if let seconds = options.seconds {
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(seconds)) {
                MainActor.assumeIsolated { editor.cancel() }
            }
        }
        app.run()
    }

    static func json(of result: [String: SplitTree?]?) -> String {
        guard let result else { return "null" }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(result) else { return "encoding failed" }
        return String(decoding: data, as: UTF8.self)
    }
}
#else
@main
struct SnapEditorDemo {
    static func main() {
        print("snap-editor-demo needs macOS")
    }
}
#endif
