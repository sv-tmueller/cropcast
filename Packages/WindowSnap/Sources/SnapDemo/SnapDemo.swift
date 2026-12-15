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
///
/// `--no-layout <displayID>` (repeatable; ids are printed at start) leaves a
/// screen without a layout, so it shows no zones. A screen connected while the
/// demo runs gets Halves too (unless `--no-layout` names its id) and the demo
/// prints `windowNumbers` again after every screen change. While running, lines on
/// stdin change things live: `modifier shift|control|option|command` swaps the
/// snap key without a restart, `quit` stops.
@main
@MainActor
struct SnapDemo {
    struct Options {
        var modifier = SnapModifier.shift
        var seconds: Int?
        var noLayout: Set<UInt32> = []
    }

    static let usage = "usage: snap-demo [--modifier shift|control|option|command] [--seconds N] [--no-layout <displayID>]..."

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
            case "--no-layout":
                guard let value = iterator.next().flatMap({ UInt32($0) }) else { return nil }
                options.noLayout.insert(value)
            default:
                return nil
            }
        }
        return options
    }

    /// Reads commands from stdin on a background queue and applies them on the main actor.
    static func listenForCommands(_ watcher: SnapWatcher) {
        let input = FileHandle.standardInput
        input.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                // End of input: stop listening instead of spinning.
                handle.readabilityHandler = nil
                return
            }
            let lines = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    for line in lines { run(command: line, on: watcher) }
                }
            }
        }
    }

    static func run(command line: String, on watcher: SnapWatcher) {
        let words = line.split(separator: " ").map(String.init)
        switch words.first {
        case "modifier":
            if words.count == 2, let modifier = SnapModifier(rawValue: words[1]) {
                watcher.modifier = modifier
                print("modifier: \(modifier.rawValue)")
            } else {
                print("usage: modifier shift|control|option|command")
            }
        case "quit":
            watcher.stop()
            print("done")
            exit(0)
        default:
            print("unknown command: \(line)")
        }
    }

    /// The ids of the screens the demo has already announced, so a screen is
    /// given its layout once and a reconnected one keeps what it has.
    @MainActor
    final class SeenScreens {
        var ids: Set<UInt32> = []
    }

    /// Gives every connected screen not seen before Halves, unless its id is
    /// in `noLayout`, and prints one line per such screen.
    static func assignLayouts(
        to layouts: inout [CGDirectDisplayID: SplitTree], seen: SeenScreens, noLayout: Set<UInt32>, event: String
    ) {
        for screen in NSScreen.screens {
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value,
                  seen.ids.insert(id).inserted else { continue }
            if noLayout.contains(id) {
                print("\(event) id=\(id) frame=\(screen.frame) layout=none")
            } else {
                layouts[id] = SnapTemplate.halves.tree
                print("\(event) id=\(id) frame=\(screen.frame) layout=halves")
            }
        }
    }

    /// After every screen change: new screens get Halves and `windowNumbers`
    /// is printed again (the watcher adds a panel per new screen).
    static func watchScreens(_ watcher: SnapWatcher, seen: SeenScreens, noLayout: Set<UInt32>) {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                print("screens changed: \(NSScreen.screens.count) connected")
                var layouts = watcher.layouts
                assignLayouts(to: &layouts, seen: seen, noLayout: noLayout, event: "new display")
                watcher.layouts = layouts
                // One turn later, so the watcher's own observer has made the
                // new screen's panel whatever the order of the two observers.
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        print("windowNumbers: \(watcher.windowNumbers)")
                    }
                }
            }
        }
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
        let seen = SeenScreens()
        assignLayouts(to: &layouts, seen: seen, noLayout: options.noLayout, event: "display")

        let watcher = SnapWatcher()
        watcher.didSnap = { displayID, frame in
            print("snapped on display \(displayID) to \(frame)")
        }
        watcher.start(layouts: layouts, modifier: options.modifier)
        print("windowNumbers: \(watcher.windowNumbers)")
        print("drag a window with \(options.modifier.rawValue) held; release the key to cancel; Ctrl-C to quit")
        print("stdin: `modifier shift|control|option|command` changes the key live, `quit` stops")
        listenForCommands(watcher)
        watchScreens(watcher, seen: seen, noLayout: options.noLayout)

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
