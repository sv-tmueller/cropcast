# WindowSnap

Window snapping (design:
`docs/superpowers/specs/2026-12-15-cropcast-window-snapping-design.md`): the
pure layout model (work package 1) and the drag watcher and window mover
(work package 2). The pure files import only `Foundation` (plus `CoreGraphics`
behind `#if canImport(CoreGraphics)`, which macOS needs for `CGRect`). The
glue files (`AXWindow`, `ZoneOverlay`, `SnapWatcher`) are wrapped entirely in
`#if canImport(AppKit)`, so the package still builds and tests on Linux. The
editor is a later package.

## What it does

- `SplitTree`: a screen's layout, a zone or a `Split` (axis, fraction 0...1,
  two children). Codable (`{"type":"zone"}` or `{"type":"split",...}`);
  fractions are clamped on init and on decode. A single zone means "no
  layout": store `tree.layout` (nil) instead of the tree.
- Editing: `splitting(at:axis:in:)` halves a zone, `merging(at:)` removes a
  zone's parent split (refused at the root), `movingLine(at:to:in:)` moves a
  line with detents at 1/2, 1/3 and 2/3 within 8 pt and stops where a zone
  would get under 200 pt. Zones are addressed by `NodePath`.
- Geometry: `zones(frame:visibleFrame:)` (zones cut to the visible frame, so
  none sits under the menu bar or Dock), `Zone.hit(at:in:)` for the zone under
  the pointer.
- `SnapFrame.frame(in:acceptedSize:)`: the zone inset by 4 pt per side; when
  the app will not shrink that far, its accepted size is kept, anchored at the
  inset zone's top-left corner.
- `SnapTemplate`: Halves, Thirds, 1 + 2 + 1 and Clear.

## Drag snapping

`SnapWatcher` (public, `@MainActor`) watches window drags of other apps:

- `start(layouts:modifier:)`: `layouts` maps a `CGDirectDisplayID` to its
  `SplitTree`; `modifier` is `.shift` (default), `.control`, `.option` or
  `.command`. Both can be changed while running (`layouts`, `modifier`).
  `stop()` removes the monitors and hides the zones.
- While the left mouse is down on a window of another app and that window
  moves (its `AXPosition` differs from the one at mouse-down while its
  `AXSize` is unchanged: a resize from the left or top edge moves the position
  too but is not a drag, and a size change during a drag ends it as a
  non-drag, so no zones and no snap), holding the key
  shows the zones of the screen under the pointer only (white, the zone under
  the pointer in the accent colour). Releasing the key hides them. Dropping
  while they are shown snaps the window to the zone under the pointer: the
  zone inset by 4 pt, applied as position, size, position, then the size is
  read back and a window that would not shrink (or cannot be resized at all) is
  re-anchored at the zone's top-left corner. Only `AXPosition` has to be
  settable for a window to snap. Without the key nothing is shown and nothing changes; a
  Shift text selection never moves a window, so it never shows zones.
- Never snapped: full-screen windows, sheets, CropCast's own windows (by pid)
  and windows on a display for which `isVirtualDisplay` returns true (that
  display also shows no zones).
- `windowNumbers`: the zone overlay panels, one per screen, created in `init`
  (so the list is complete before `start`), hidden between drags and never
  closed, so a capture filter built from them keeps covering them. The list
  grows when a screen connects (its panel is created on the screen-parameters
  notification, even while the watcher is stopped); re-read it, or exclude by
  application, after a screen change. `init` needs `NSApplication` to exist.
- Needs the Accessibility permission, which the watcher does not request (the
  app does, design "Turning it on"). Without it nothing snaps. It only observes
  events (global `NSEvent` monitors); it never uses an event tap.
- Logs with `os.Logger` (subsystem `com.github.sv-tmueller.cropcast`, category
  `snap`, `.notice` and `.error` only).

Pure and unit-tested: `SnapDragRule` (the drag rule), `GlobalSpace` (AppKit to
AX coordinates, screen picking), `SnapEligibility` (never-snap), `ZonePicker`
(screen and zone under the pointer), `WindowMover` (the move sequence, over a
fake window). The AX lookup, the overlay panels and the monitors are glue and
need the checklist below.

### Demo

`swift run --package-path Packages/WindowSnap snap-demo [--modifier shift|control|option|command] [--seconds N] [--no-layout <displayID>]...`
gives every screen a Halves layout (except the displays named by `--no-layout`,
which have none and show no zones; the ids are printed at start), asks for
Accessibility once (grant it to the terminal app you run it from, then run
again) and prints the overlay window numbers and every snap. While it runs,
type `modifier option` (or `shift`, `control`, `command`) on stdin to change the
snap key without a restart, or `quit` to stop.

### Manual checklist

Run `snap-demo` on a Mac with Accessibility granted:

- [ ] Shift-drag a Safari window on the ultrawide: the zones show on that
      screen only, the hovered zone is blue, releasing the mouse fills it with
      a small gap (4 pt per side, 8 pt between two snapped windows).
- [ ] A drag without Shift behaves exactly as before and shows no zones;
      selecting text with Shift held shows no zones.
- [ ] Resizing a window from its top or left edge with Shift held shows no
      zones and the drop does not move the window back.
- [ ] Press Shift after the drag started: zones appear; release Shift before
      the drop: they vanish and the window stays where dropped.
- [ ] Type `modifier option` in the demo's terminal: Option now shows the
      zones and Shift no longer does, with no relaunch.
- [ ] Start with `--no-layout <id>` for one screen: dragging a window over it
      shows no zones and the drop does not snap; the other screens still do.
- [ ] Drag between two screens: the zones follow the pointer to the other
      screen, including a screen left of or above the primary.
- [ ] A full-screen window, a sheet and a window of the demo itself do not snap.
- [ ] A window with a large minimum size, and one that cannot be resized, sit
      in the zone's top-left corner.
- [ ] Connect or disconnect a display while the demo runs: the printed
      `windowNumbers` need a re-read (grow by one panel per new screen) and
      zones show on the new screen.
- [ ] Ctrl-C leaves no overlay on screen.

### App wiring (package 4)

Design checks that need the app and are not covered by the demo; they belong
to the wiring package:

- [ ] Fresh install: no Accessibility prompt until "Snap windows to zones" is
      turned on (the package never asks; the demo does, on purpose).
- [ ] Changing the key in Settings to Option works without a relaunch (the
      demo covers the watcher's side: `modifier` is read at each event).
- [ ] During a Teams share of the frame region, Shift-drag a window inside the
      region: viewers never see the zones (the overlay panels' `windowNumbers`
      and application exclusion in the capture filter).

## Conventions

- All rects are in top-left-origin (y-down) space, like the Accessibility API
  and global CoreGraphics coordinates. The caller flips `NSScreen` rects
  (y-up) before use.
- `SplitAxis.across` is a horizontal line (first child on top); `.down` is a
  vertical line (first child on the left). `fraction` is the first child's
  share of the split's extent.
- Zone hit tests are half-open: a point on a line belongs to the zone after
  it, and the right and bottom edges of the screen are outside.
- Rect maths uses plain `Double` edges, not `CGRect.minX` and friends, so NaN,
  infinity and negative sizes give the same answer on Linux and macOS (an
  unusable rect has no zones and no frame).

## Tests

- macOS: `scripts/swift-test.sh Packages/WindowSnap`
- Linux (the package is Foundation-only): `swift test --package-path Packages/WindowSnap`

The root package does not depend on this package yet; CI runs this package's
own tests on the macOS runner, which is the only build of the glue files.

## Manual verification

The layout model is pure: run the macOS test command above and confirm it
passes. The drag watcher, overlays and mover are checked with the "Drag
snapping" checklist above. The editor's checks belong to its own package.
