# VirtualDisplay

Creates and removes a virtual display named "CropCast" (2560x1440 by default,
or any even size from 360 to 16384 pixels per side; 60 Hz, non-HiDPI) with the private `CGVirtualDisplay` API, so screen-sharing tools such
as Teams list it as a screen. It also places the display in the arrangement so
it touches the main display only at its bottom-left corner.

Standalone SwiftPM package. No dependency on other CropCast modules.

## API

```swift
let display = try await VirtualDisplay.start()   // throws VirtualDisplayError; 2560x1440
let wide = try await VirtualDisplay.start(width: 1920, height: 1440)   // another size
display.displayID                                // CGDirectDisplayID
display.stop()                                   // safe to call twice; also on deinit
```

`width` and `height` are pixels. Both must be even and between 360 and 16384
(`VirtualDisplaySize.validate(width:height:)` is the pure check); anything else
throws `.invalidSize` before anything is created. The size is fixed for the life
of the display; there is no resize. `display.width` and `display.height` echo it.

`start()` is all-or-nothing: it creates the display, waits (up to about 2 s)
until it shows up in `CGGetActiveDisplayList`, then moves it into place. On any
failure nothing is left behind.

`VirtualDisplayError`: `apiUnavailable(String)`, `creationFailed(String)`,
`settingsRejected`, `didNotComeOnline`, `placementFailed(CGError)`,
`invalidSize(width:height:)`. It conforms
to `LocalizedError`, so `error.localizedDescription` is a readable sentence for
each case.

**Requires the AppKit event loop.** The process must run `NSApplication.run()`
(any real app does) for the rest of its life once it calls `start()`, not only
while a display exists. Under Swift's async main (top-level `await`) or a bare
`CFRunLoopRun()`, CoreGraphics stops refreshing this process's display list
after the placement transaction. `stop()` still removes the display system-wide
(other processes and `system_profiler` see it gone within about a second), but
`CGGetActiveDisplayList` in the calling process keeps listing it until exit, and
the next `start()` throws `.didNotComeOnline`. This shows up for new display
identities and for a second start in the same process. `vdisplay-demo` runs
`NSApplication.run()` for this reason; `--cycles N` checks repeated start/stop
in one process with the package's fixed serial.

Not handled here: the private `terminationHandler`, sleep/wake and display
reconfiguration. The integration batch owns that.

## Design notes

- All private-API use is in one file, `Sources/CVirtualDisplayShim/CVirtualDisplayShim.m`.
  The classes are looked up with `NSClassFromString` and every selector is
  checked first, so nothing links against the private classes. If a future macOS
  removes them, `start()` throws `.apiUnavailable` instead of the app failing to
  launch with "Symbol not found". Objective-C exceptions are caught there too.
- The private `@interface` declarations are in `CGVirtualDisplayPrivate.h`,
  deliberately outside `include/`, so Swift never sees them.
- Placement (`Placement.origin(mainBounds:displaySize:)`) is a pure function:
  `(main.minX - width, main.maxY)` in CoreGraphics global coordinates, i.e.
  (-2560, 1440) next to a 5120x1440 main display. The top corners are avoided
  because users aim for the menu bar there, and the bottom-right is the default
  Quick Note hot corner.
- The display uses a fixed vendor/product/serial so macOS does not remember a
  new display on every run.

## Commands

```sh
swift build --package-path Packages/VirtualDisplay
scripts/swift-test.sh Packages/VirtualDisplay
swift run --package-path Packages/VirtualDisplay vdisplay-demo --seconds 30
# other sizes, for the Teams test (bad input prints usage and exits 2)
swift run --package-path Packages/VirtualDisplay vdisplay-demo --size 1920x1440 --seconds 120
# start/stop 5 times in one process; exit 1 if any stop leaves the display
swift run --package-path Packages/VirtualDisplay vdisplay-demo --cycles 5 --seconds 1
# D1 check: must print nothing (no direct link to the private classes)
nm -um Packages/VirtualDisplay/.build/debug/vdisplay-demo | grep 'OBJC_CLASS_\$_CGVirtualDisplay'
```

`--size WxH` creates the display at that pixel size (default 2560x1440) and logs
it. It is checked like `start(width:height:)`: a malformed size, an odd side or a
side outside 360 to 16384 prints usage and exits 2.

Unit tests never create a real display (the failure-path tests inject bogus
class names). The demo is the real-path check: it logs the active display count
before, during and after, plus the requested and actual placement, and exits 0
only if the count went N -> N+1 -> N. With `--cycles N` it repeats start/stop N
times in one process (polling up to 5 s after each stop) and exits 1 if any
cycle fails. Option parsing and the pass/fail rule live in the internal
`VirtualDisplayDemoSupport` target and are unit-tested.

## Manual verification checklist

Run from a GUI terminal session, not over SSH.

- [ ] `vdisplay-demo --seconds 30` exits 0 and logs `N -> N+1 -> N` display counts.
- [ ] `vdisplay-demo --cycles 5 --seconds 1` exits 0 (`5/5 cycles passed`); run it a few times.
- [ ] While it runs, System Settings > Displays lists "CropCast" (2560x1440).
- [ ] The arrangement shows CropCast touching the main display only at its
      bottom-left corner. If macOS adjusted the position, the demo log shows
      requested vs actual bounds; note what macOS did.
- [ ] While it runs, the Teams share picker lists one more screen (it may be
      named "Screen N" rather than "CropCast").
- [ ] `vdisplay-demo --size 1920x1440 --seconds 30` exits 0 and System Settings >
      Displays lists CropCast at 1920x1440. `--size 1921x1440`, `--size 1920`,
      `--size 200x200` each print usage and exit 2 without creating a display.
- [ ] **Teams test** (from `docs/superpowers/specs/2026-12-14-cropcast-frame-shape-design.md`,
      before the frame shape app wiring is built). Run `vdisplay-demo --size 1920x1440 --seconds 300`,
      then again with `--size 2000x1100`; in a real Teams call share that screen each time.
      - Pass: Teams shares it and viewers see the whole screen without bars or crop.
      - Teams adds bars but still shares: acceptable; note it in this README.
      - Teams refuses a non-16:9 screen: stop and bring it back to the owner.
- [ ] After the demo exits, the display is gone from System Settings > Displays.
- [ ] Ctrl-C during the run also removes the display.
