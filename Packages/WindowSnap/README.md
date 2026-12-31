# WindowSnap

Window snapping (design:
`docs/superpowers/specs/2026-12-15-cropcast-window-snapping-design.md`): the
pure layout model (work package 1), the drag watcher and window mover
(work package 2) and the on-screen layout editor (work package 3). The pure files import only `Foundation` (plus `CoreGraphics`
behind `#if canImport(CoreGraphics)`, which macOS needs for `CGRect`). The
glue files (`AXWindow`, `ZoneOverlay`, `SnapWatcher`, `EditorViews`,
`LayoutEditor`) are wrapped entirely in `#if canImport(AppKit)`, so the package
still builds and tests on Linux.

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
- `lines(frame:visibleFrame:)`: one `SplitLine` per split (its path, axis and
  visible segment, cut to the visible frame and consistent with `zones`), for
  the editor to draw lines and handles.
- `LayoutEditorState`: what the editor holds (a tree per screen, the selected
  zone, the enabled actions, split, merge, move a line, templates, keys and
  the outcome), pure and unit-tested.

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
snap key without a restart, or `quit` to stop. A screen connected while the
demo runs gets Halves too (unless `--no-layout` names its id), and the demo
prints `windowNumbers` again after every screen change.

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
- [ ] Connect a display while the demo runs: it prints `screens changed`, a
      `new display id=... layout=halves` line (`layout=none` if its id was
      given with `--no-layout`) and `windowNumbers` again, with one more panel
      than before; Shift-drag a window over the new screen: the zones show
      there. Disconnect it again: the demo prints `screens changed` and
      `windowNumbers` (the list does not shrink) and the other screens still
      snap.
- [ ] Ctrl-C leaves no overlay on screen.

## Editor

`LayoutEditor` (public, `@MainActor`) is the on-screen layout editor:

- `open(layouts:completion:)`: `layouts` maps a screen key to its stored
  `SplitTree` (the key comes from the `screenKey` closure, by default
  `display-<CGDirectDisplayID>`; the app passes its display identity). The
  editor opens on every screen at once, each showing its own layout (a single
  zone where it has none; not on a display for which `isVirtualDisplay` is
  true). `completion` is called once: with a map from screen key to optional
  tree on Done or Return (a screen left as a single zone maps to nil, which
  means "no layout"), or nil on Cancel or Esc. The map holds only the screens
  that were shown when the editor opened: a key missing from it means
  "unchanged" (the caller keeps what it has stored). Returns false when it is
  already open. `cancel()` closes it as Cancel. The API is `init()` plus the
  settable `screenKey` and `isVirtualDisplay`, `open`, `cancel`, `isOpen`
  (whether the editor is open) and `windowNumbers`.
- Two displays that map to the same key: only the first is shown, so there is
  one canvas and one toolbar per key.
- Click a zone to select it; its bar offers Split across, Split down (each at
  1/2; disabled where a half would be under 200 pt) and Merge (disabled for the
  root). Each line has a handle in its middle; dragging it moves the line with
  the 1/2, 1/3, 2/3 detent and the 200 pt floor. One toolbar, centred at the
  top of the screen under the pointer: "Start from..." (Halves, Thirds,
  1 + 2 + 1, Clear; it replaces the layout of the selected zone's screen, else
  the toolbar's screen), Cancel and Done. Return saves, Esc discards, every
  other key is ignored.
- The editor windows are borderless, cover each screen entirely (menu bar
  included) above normal windows, and are created in `init` and only hidden,
  never closed, like the zone overlays. `windowNumbers` lists them for the
  capture filter (it grows when a screen connects; re-read it after a screen
  change).
- CropCast is an accessory app, so Return and Esc only arrive if the editor
  window is key: `open` remembers the app that was in front (unless it is
  CropCast), calls `NSApp.activate()`, makes the window under the pointer key
  (the windows can become key even though they are borderless), checks a turn
  later and asks again if it is not, and the bars' buttons never take keyboard
  focus but do accept the click that makes their window key. When the editor
  closes, the app that was in front is activated again. Logs with `os.Logger`
  (`.notice` only).
- Keys: the window's `performKeyEquivalent` handles Return and Esc and
  swallows every other key equivalent, so Cmd-, Cmd-Q and Cmd-W do nothing
  while the editor is open; `keyDown` ignores all other keys.

### Known limits

- If the screens change while the editor is open (a display connects or
  disconnects, a resolution change), the editor does not re-layout: its
  windows keep their frames, and a new screen is not shown. The caller can
  `cancel()` on a screen change.
- The result only has the screens shown when the editor opened; a missing key
  means "unchanged".
- Two displays with the same key: only the first is shown.
- The button bar of the selected zone can cover the zone's text when the zone
  is small.

### Look (mockup EditorOnScreen)

The look follows the owner's mockup. "From the mockup" is its description, so
it can be checked without the link; "Implementation choices" are details the
mockup does not give and the code chose.

#### From the mockup

- Each zone has 8 pt rounded corners. An unselected zone has a 1 pt dashed
  white border (45% alpha) and a white 6% fill. The selected zone has a 2 pt
  solid border #8fb8ff and a fill rgba(64,132,255,0.30), the accent blue
  family.
- Lines are 4 pt solid white. Each handle is a white pill (14 x 40 for a
  vertical line, 40 x 14 for a horizontal one) in the line's middle.
- The zone action bar sits inside the selected zone, near its top-left (about
  24 pt in, 38 pt down). It is a dark panel (rgba(30,30,32,0.92)) with the
  buttons Split across / Split down / Merge (white on #3a3a3c).
- The toolbar is top-centre: a light panel (rgba(245,245,247,0.96), 44 pt
  tall) holding "Editing: <screen name>" (`NSScreen.localizedName`) on the
  left, then "Start from...", Cancel and Done (filled #2f6fd6, white).
- A hint sits near the bottom-right of the toolbar's screen in white at 75%
  alpha.

#### Implementation choices

Not in the mockup; the code chose them:

- Lines have rounded ends (2 pt radius); handles, bars and the toolbar have
  shadows.
- Radii: 7 pt for a handle, 9 pt for the zone bar, 12 pt for the toolbar,
  6 pt for the bar's buttons.
- The zone bar has 6 pt padding and 6 pt gaps; the unselected zone's dash
  pattern is 5 pt on, 4 pt off.
- Text is 12 pt on the bar's buttons; the toolbar's "Editing: ..." title is
  bold.
- Cancel is white with a grey border; Done's text is bold.
- The hint reads "Click a zone to select it. Drag a line's handle to move it.
  Esc cancels." in 13 pt.
- Each zone shows two centred lines of white text in the system font. Line 1
  (20 pt, semibold) is the zone's share of the usable area of the screen
  (`visibleFrame`), width × height in percent with at most one decimal place:
  `33.3 % × 100 %`. Line 2 (14 pt) is the size in points that a snapped window
  gets in the zone: `845 × 1407`. The numbers change while a line is dragged
  (`ZoneSizeText`, unit-tested).
- When the zone bar's mockup position would sit under the toolbar (a top zone
  whose left edge is near the centre, such as the right half of Halves or the
  middle of Thirds, on the toolbar's screen), the bar goes just below the
  toolbar, 8 pt under it, with the same x (`ZoneBarPlacement`, unit-tested).

Pure and unit-tested: `lines(frame:visibleFrame:)`, `ZoneBarPlacement`,
`ZoneSizeText` and `LayoutEditorState` (selection, enabled actions, split, merge, line drag,
templates, keys, result).
The windows, drawing, bars and focus are glue and need the checklist below.

### Editor demo

`swift run --package-path Packages/WindowSnap snap-editor-demo [--empty] [--seconds N]`
opens the editor on every screen (the first screen starts with Halves, the
others with a single zone; `--empty` starts every screen as a single zone),
prints the editor window numbers, and when it ends prints the result as JSON:
screen key to layout, `null` for a screen left as a single zone, or just `null`
after Cancel or Esc. `--seconds N` cancels after N seconds.

### Editor manual checklist

Run `snap-editor-demo` on a Mac, ideally with two screens:

- [ ] The editor shows on every screen at once; each screen shows its own
      layout, a single zone where it has none.
- [ ] Return and Esc work at once, without clicking first (the demo is an
      accessory app: the editor must have taken keyboard focus). Other keys
      do nothing and do not beep.
- [ ] The editor matches "From the mockup" under "Look" above; the details
      under "Implementation choices" are not checked against the mockup.
- [ ] Click a zone: it turns blue and a small bar appears in it, near its
      top-left corner. Split across
      and Split down halve it; Merge joins it with its sibling; Merge is
      disabled for a single zone, a split is disabled on a zone under 400 pt.
- [ ] On the toolbar's screen, with Halves, select the right half (or the
      middle zone of Thirds): its bar sits just below the toolbar, fully
      visible and clickable, not under it. Select the left half: the bar is
      at its top-left as before.
- [ ] Drag a line's handle: the line follows, clicks to 1/3, 1/2 and 2/3 within
      8 pt and stops where a zone would get under 200 pt.
- [ ] Each zone on each screen shows its share of the usable area in percent
      and, below it, the window size in points, in its centre. A screen with
      one zone shows them also.
- [ ] Drag a line's handle: the numbers of the zones beside the line change
      during the drag.
- [ ] On a screen without a Dock at its side, split the zone down, then split
      the right half down. Drag the long line (from the first split) until it
      clicks onto its 1/3 position: the three zones show `33.3 %` as their
      width.
- [ ] A line stops at the line it meets (a T), and handles sit in the middle of
      each line's visible part.
- [ ] The toolbar is once, at the top of the screen under the pointer (below
      the menu bar). "Start from..." > Thirds on the selected zone's screen
      replaces that screen only; with nothing selected it replaces the
      toolbar's screen.
- [ ] Done (or Return) prints every screen's layout as JSON; a screen that is
      one zone prints `null`. "Start from..." > Clear, then Done, prints `null`
      for that screen.
- [ ] Cancel (or Esc) prints `null` for the whole result and discards every
      screen's edits.
- [ ] The editor covers the menu bar and the Dock area; the demo then exits and
      leaves no window on screen.
- [ ] After Done or Esc the app that was in front (say Safari) is in front
      again and takes keystrokes.
- [ ] After selecting a zone on screen 2, the first click on Done or
      "Start from..." on the toolbar's screen works at once.
- [ ] Second screen: its zones, lines and bars line up with its own frame
      (including a screen left of or above the primary).

### App wiring (package 4)

Design checks that need the app and are not covered by the demo; they belong
to the wiring package:

- [ ] Fresh install: no Accessibility prompt until "Snap windows to zones" is
      turned on (the package never asks; the demo does, on purpose).
- [ ] Changing the key in Settings to Option works without a relaunch (the
      demo covers the watcher's side: `modifier` is read at each event).
- [ ] During a Teams share of the frame region, Shift-drag a window inside the
      region: viewers never see the zones (the overlay panels' `windowNumbers`
      and application exclusion in the capture filter). The same for the
      editor: open it while sharing; viewers never see it (`windowNumbers` of
      `LayoutEditor`).
- [ ] Cmd-, and Cmd-Q do nothing while the editor is open (the app's main menu
      must not open Settings or quit underneath it).
- [ ] After Done, the next drag uses the new layout.
- [ ] A screen with no layout shows no zones.
- [ ] Clear then Done removes a screen's layout.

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
snapping" checklist above, the editor with the "Editor manual checklist".
