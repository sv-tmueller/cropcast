# CropCast window snapping (zones, like BentoBox Tiled)

Date: 2026-12-15. Status: approved by the owner.
Builds on `2026-10-22-cropcast-design.md` and
`2026-12-14-cropcast-settings-tabs-design.md`.
Mockups: private canvas "CropCast window snapping mockups" on claude.ai
(`https://claude.ai/artifact/WrGkVAGM3T3uRC5M7KZRXS`).

## Intent

The owner wants one app instead of buying another: the core of BentoBox's
"Tiled" window snapping inside CropCast. Each screen is divided into zones by
horizontal and vertical lines. While dragging a window with a modifier key
held, the zones appear and dropping the window fills the zone under the
pointer.

It is a general window snapper, anywhere on the physical screens
**(owner)**, not tied to the shared frame.

## Goals

- Per-screen layouts of zones made by lines that may stop at another line
  (a split tree), edited on the screen itself.
- Shift-drag (key configurable) shows the zones; release snaps the window.
- Small, reliable, and invisible to people who only share screens.

## Non-goals

- Keyboard shortcuts per zone, "dragless" snapping, moving windows between
  zones by key.
- Spanning one window across several zones.
- Freeform or overlapping zones (BentoBox "Windowed").
- A different layout per macOS Space.
- A configurable gap between windows.
- Snapping on CropCast's virtual display.
- Importing BentoBox or FancyZones layouts.

## Anti-goals

- Zones or the editor appearing in a Teams share.
- Asking for Accessibility permission from people who never turn snapping on.
- Snapping, or any change of drag behaviour, while the snap key is not held.
- Breaking or slowing down screen sharing.

## Constraints

- Moving and resizing other apps' windows and watching global mouse and key
  events need the **Accessibility** permission. Like Screen Recording, the
  grant is tied to the code signature; the self-signed certificate
  (`make signing-cert`, self-update design) keeps it across rebuilds and
  updates.
- Swift 6, SwiftPM, Command Line Tools only, Swift Testing through
  `scripts/swift-test.sh`. Modules under `Packages/` never import each other.
  Private API stays in `Packages/VirtualDisplay` only (architecture rule 2).
- CropCast's own windows are always excluded from capture (architecture
  rule 4).
- The development host is a Linux VPS: package tests run on the owner's Mac
  (see batch #60).

## Approaches

How the drag is observed and the window moved (the owner handed this over;
**(call)**):

1. **Global event monitors plus the Accessibility API (chosen).**
   `NSEvent` global monitors for left-mouse drag, mouse up and modifier
   changes; at drag start the window under the pointer is found with
   `AXUIElementCopyElementAtPosition` (walking up to its `AXWindow`); on
   release its `AXPosition` and `AXSize` are set. Observes only, never blocks
   events. This is how open-source snappers (Rectangle and others) work.
2. **A `CGEventTap`.** Same permission, can also swallow events. Rejected:
   nothing here needs to change or block events, and a tap that stalls slows
   every mouse event on the Mac.
3. **Per-app Accessibility observers** (`kAXWindowMovedNotification`).
   Rejected: one observer per running app, notifications arrive after the
   fact and late, more to keep alive.

Private window-server APIs were not considered (architecture rule 2).

Where the editor lives (owner picked from the mockups):

- **A. On the screen itself (chosen, owner).** A full-screen editor overlay on
  the screen being edited. Exact placement; costs a second overlay next to the
  frame.
- B. A miniature in the Settings tab. Rejected: on a 49" ultrawide the
  miniature is about a seventh of the real size.

## Decisions

### Turning it on

- **(call)** Settings gets a third tab, **Snapping**: General | Snapping |
  About. It holds:
  - "Snap windows to zones", off by default.
  - "Hold while dragging": a picker with Shift (default), Control, Option,
    Command **(owner: Shift, configurable)**.
  - The Accessibility status: "Allowed", or "Not allowed" with an
    "Open Accessibility Settings…" button.
  - "Edit layout on screen…", and per screen a line "No layout yet" when the
    screen has none.
- **(call)** Accessibility is asked for the first time the switch is turned
  on (`AXIsProcessTrustedWithOptions` with the prompt), never at launch.
  While it is not granted, the switch stays on, nothing snaps, and the status
  row says what to do. The app notices a grant without a relaunch (re-check
  when Settings becomes key and every few seconds while not granted).
- **(call)** The menu bar menu gets "Edit Snap Layout…" (only while snapping
  is on).

### Layouts

- **(owner)** Lines may stop at another line (BentoBox Tiled). Model: per
  screen a split tree. A node is a zone (leaf) or a split (across or down,
  with a fraction 0…1 and two children).
- **(call)** Fractions, not points, so a layout survives a resolution change.
  The zone rect is computed in the screen's `frame` (not `visibleFrame`) and
  then intersected with `visibleFrame`, so zones stop at the menu bar and the
  Dock.
- **(call)** Layouts are stored per physical screen in UserDefaults (JSON),
  keyed the same way the frame stores its position per screen
  (`RegionFrame/DisplayIdentity.swift`). A screen with no stored layout has no
  zones.
- **(call)** A tree that is a single zone (no splits) means "no layout": Done
  removes the stored layout for that screen instead of saving it, so a whole
  screen is never one zone. Model: an optional tree per screen. The editor's
  "Start from…" menu also offers **Clear** (back to a single zone).
- **(call)** "Start from…" templates: Halves (1|1), Thirds (1|1|1), and
  1 + 2 + 1 (a quarter, a half, a quarter). Picking one replaces the layout
  being edited.

### Editing (on the screen)

- **(owner)** The editor covers the screen being edited, at full size.
- **(call)** It opens on every physical screen at once, each showing its own
  layout (a single zone where it has none). The toolbar appears once, centred
  at the top of the screen under the pointer, with "Start from…" (applies to the screen of the selected zone, or the
  toolbar's screen when no zone is selected), Cancel and Done. There is no
  screen picker. **Done saves every screen; Cancel discards every screen.**
  The editor's result is a map from screen key to optional tree, or nil on
  cancel.
- **(call)** Click a zone to select it; a small bar beside it offers
  **Split across** (horizontal line), **Split down** (vertical line), each at
  ½, and **Merge** (removes the zone's parent split, so the zone and its
  sibling become one zone; disabled for the root).
- **(call)** Each line has a handle in its middle. Dragging moves the line
  within its split. Lines click to ½, ⅓ and ⅔ of the split's extent within
  8 pt. No zone gets smaller than 200 pt on either side; a drag stops there.
- **(call)** Return or Done saves; Esc or Cancel discards. The editor
  ignores all other keys.
- **(call)** While a share session is starting, sharing or stopping, the
  editor can still open (its windows are excluded from capture like the
  frame's).

### Snapping

- **(owner)** While a window drag is in progress and the snap key is held,
  the zones appear on the screen under the pointer only. Releasing the key
  hides them. Dropping while they are shown snaps the window to the zone
  under the pointer.
- **(call)** A drag means: the left mouse went down on a window of another
  app, and the window's position changed during the drag (so a text
  selection or a drag inside a window never shows zones). Determined by
  reading the window's `AXPosition` at mouse-down and on the first drag
  events.
- **(call)** Snapped frame = the zone rect inset by 4 pt on each side
  (8 pt between neighbouring windows), applied as position, then size, then
  position again (some apps clamp size against their old position).
- **(call)** A window that will not shrink to the zone keeps the smallest size
  the app accepts and sits in the zone's top-left corner. The Accessibility
  API does not report a minimum size, so the mover sets the size, reads it
  back, and re-anchors the window at the zone's top-left inset. The pure
  function takes the accepted size as input. Full-screen windows, sheets,
  CropCast's own windows and windows on the virtual display are never
  snapped.
- **(call)** Zones look like the mockup: translucent white zones with a white
  border, the zone under the pointer in system accent blue.

### Teams

- The zone overlay and the editor are CropCast windows and must never be
  captured. The capture filter excludes CropCast by application
  (`ContentFilterPlan.excludingApp`); the fallback lists CropCast's windows
  one by one (`excludingWindows`). **(call)** The snap package exposes its
  window numbers (like `FrameOverlay.windowNumbers`) and keeps its overlay
  windows alive for the app's life (hidden, not closed), so a fallback filter
  built at share start still covers them.

## Work packages

Each one issue, one branch, one PR.

1. **`Packages/WindowSnap`: layout model** (pure, size:M). Split tree type,
   Codable; split, merge, move-line rules with the ½ ⅓ ⅔ detent and the
   200 pt floor; zone rects from a screen frame and visible frame; hit test
   (point → zone); snapped frame with inset and minimum size; templates.
   Unit tests only.
2. **`Packages/WindowSnap`: drag watcher and window mover** (glue, size:M).
   Global monitors, the drag rule, AX lookup and move, the zone overlay
   window per screen, `windowNumbers`. A demo executable that snaps with a
   hard-coded layout. README with a manual checklist.
3. **`Packages/WindowSnap`: on-screen editor** (glue, size:M). The editor
   overlay per the decisions above, returning the edited tree or nil on
   cancel. Demo flag to open it.
4. **App wiring** (root, size:M). Snapping tab, permission flow, storage per
   screen, menu item, starting and stopping the watcher, excluding the
   overlays from capture.

1 comes first; 2 and 3 depend on 1's types; 4 on all three. That is three
batches at least (1; then 2 and 3; then 4).

## Left to the builder

- Type and file names (module-unique, like `RegionPreset`).
- How the drag watcher's state machine is factored, as long as the drag rule
  and the snap rule are pure and unit-tested.
- The exact look of handles and toolbars, within the mockups.
- Log lines: `os.Logger`, subsystem `com.github.sv-tmueller.cropcast`,
  category `snap`, public privacy, never `.info` or `.debug`.

## Manual verification (owner)

- [ ] Fresh install: no Accessibility prompt until "Snap windows to zones" is
      turned on.
- [ ] Shift-drag a Safari window on the ultrawide: zones show, the hovered
      zone is blue, release fills it with a small gap.
- [ ] A drag without Shift behaves exactly as before; selecting text with
      Shift held shows no zones.
- [ ] Changing the key to Option works without a relaunch.
- [ ] Editor: split, merge, drag a line to ⅓, Done; the next drag uses it.
      Esc throws changes away.
- [ ] The editor shows on every screen; Done saves both, Esc discards both.
- [ ] Second screen has its own layout; a screen with none shows no zones;
      "Start from… › Clear" then Done removes a screen's layout.
- [ ] During a Teams share of the frame region, Shift-drag a window inside
      the region: viewers never see zones; the editor is not visible to them
      either.
- [ ] A window with a large minimum size sits in the zone's corner.
