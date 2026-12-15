import Foundation
#if canImport(AppKit)
import AppKit
import ApplicationServices
import WindowSnap

/// Manual verification demo for the WindowSnap drag watcher.
///
/// Gives every screen a hard-coded Halves layout and snaps windows dragged
/// with the snap key held (Shift by default). Needs the Accessibility
/// permission for the app that runs it (the terminal, when started from
/// there); it asks once at start. Prints the overlay window numbers and every snap.
@main
@MainActor
struct SnapDemo {
    struct Options {
        var modifier = SnapModifier.shift
        var seconds: Int?
    }

    static let usage = "usage: snap-demo [--modifier shift|control|option|command] [--seconds N]"

    static func parse(_ arguments: [String]) -> Options? {
        var options = Options()
        var iterator = arguments.makeIterator()
        while let argument = iterator.next() {
            switch argument {
            case "--modifier":
                guard let value = iterator.next().flatMap({ SnapModifier(rawValue: $0) }) else { return nil }
                options.modifier = value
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

        // Prompts the first time; the literal is kAXTrustedCheckOptionPrompt.
        let trusted = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        print("accessibility granted: \(trusted)")
        if !trusted {
            print("grant Accessibility to this app in System Settings > Privacy & Security, then run again")
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        var layouts: [CGDirectDisplayID: SplitTree] = [:]
        for screen in NSScreen.screens {
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { continue }
            layouts[id] = SnapTemplate.halves.tree
            print("display id=\(id) frame=\(screen.frame) layout=halves")
        }

        let watcher = SnapWatcher()
        watcher.didSnap = { displayID, frame in
            print("snapped on display \(displayID) to \(frame)")
        }
        watcher.start(layouts: layouts, modifier: options.modifier)
        print("windowNumbers: \(watcher.windowNumbers)")
        print("drag a window with \(options.modifier.rawValue) held; release the key to cancel; Ctrl-C to quit")

        if let seconds = options.seconds {
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(seconds)) {
                MainActor.assumeIsolated {
                    watcher.stop()
                    print("done")
                    exit(0)
                }
            }
        }
        app.run()
    }
}
#else
@main
struct SnapDemo {
    static func main() {
        print("snap-demo needs macOS")
    }
}
#endif
