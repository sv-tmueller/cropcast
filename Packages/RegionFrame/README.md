# RegionFrame

The movable, resizable frame overlay that marks the region CropCast mirrors.
It is 16:9 by default, or 4:3 or free (see `shape`).
Pure geometry, border layout and persistence are unit tested; the AppKit panels
are verified by hand with the demo.

## Design

- **Click-through by construction.** The frame is four thin border panels
  (`NSPanel`, borderless, non-activating) placed *inside* the region rect. No
  window covers the interior, so clicks, scrolls and typing always reach the app
  below. Strips sit inside the rect (not outside) because presets touch the
  display edges.
- **Strips never move on their own.** Each panel is `isMovable = false` and its
  view has `mouseDownCanMoveWindow == false`, so the window server cannot drag,
  tile or resize a single strip. Only the band drag and the handles change the
  frame. As a backstop, an outside change to a strip's frame snaps all four back
  to the current region, without `regionDidChange` and without writing
  `RegionFrame.state.v1`.
- **Shapes** (`RegionShape`, `overlay.shape`, default `.sixteenNine`):
  - `.sixteenNine` is exactly 16:9: `w = 16k`, `h = 9k` with `k` a whole number
    of points, so `w*9 == h*16`. Minimum 640x360 (`k = 40`); maximum is the
    largest that fits.
  - `.fourThree` is exactly 4:3: `w = 4k`, `h = 3k`. Minimum 640x480 (`k = 160`);
    maximum is the largest that fits.
  - `.free` is any width and height in whole points, at least 360 pt per side,
    never larger than the display.
- **Shape switch.** Setting `overlay.shape` while idle keeps the frame's centre
  and height, recomputes the width on the new shape's steps, then clamps
  (shrinking if needed). The frame stays on its display, the change is saved like
  a preset, `regionDidChange` fires if the rect changed and a drag in progress is
  cancelled. Free keeps the rect as it is. While `style == .live` the shape is
  fixed: a new value is ignored. A stored rect that is an exact frame of a
  different fixed shape is re-fitted the same way when the frame is shown; any
  other stored rect is clamped as before. The shape itself is not persisted here;
  the app owns that.
- **Handles.** Corners are L-shaped brackets, edges have a bar at their midpoint,
  the rest of the band moves the frame. In the fixed shapes resizing a corner
  keeps the opposite corner fixed (the dominant drag axis decides the size);
  resizing an edge keeps the opposite edge fixed and re-centres the other
  dimension (shifted, never shrunk, to stay inside). In Free a corner changes
  width and height independently, an edge changes only its own dimension and the
  other one stays as it was.
- **Clamped to the display** (`NSScreen.frame`, not `visibleFrame`, so a
  2560x1440 slot fits under the menu bar). Dragging never crosses displays; use
  `show(on:)` or `apply(preset:on:)` to change display.
- **Presets** (`RegionPreset`): `.left`, `.center`, `.right` are the largest
  frame of the chosen shape that fits, centred vertically (full display height
  on a wide display). In Free they keep the frame's current ratio (16:9 if there
  is none) at full display height; if that is wider than the display, both sides
  are scaled down to the display width.
- **Style** (`FrameStyle`): `.idle` is blue (default), `.live` is red; the app
  sets `.live` while a share session runs. A style change only redraws the four
  existing panels. It never places, saves, shows or hides the frame, never fires
  `regionDidChange`, never writes `RegionFrame.state.v1` and never recreates a
  panel, so `windowNumbers` stay valid for a capture filter that lists them once.
  It can be set while the frame is hidden and survives hide, show and presets.
- **Lock** (`isLocked`, off by default): while true the four panels ignore the
  mouse (`ignoresMouseEvents`), so clicks and drags on the band reach the app
  underneath, and a drag in progress is cancelled where it stands (the frame
  stays at the last step, nothing is saved). It only blocks the mouse:
  `show(on:)`, `hide()` and `apply(preset:on:)` still work. Like `style`, it never
  recreates a panel, never fires `regionDidChange` and never writes
  `RegionFrame.state.v1`, so `windowNumbers` stay valid. RegionFrame does not
  persist it; the app owns that.

## API

```swift
let overlay = FrameOverlay(defaults: .standard)   // the app passes .standard
overlay.regionDidChange = { region in /* FrameRegion(displayID:rect:) */ }
overlay.show(on: displayID)
overlay.apply(preset: .right, on: displayID)
overlay.shape = .fourThree // .sixteenNine (default) or .free; re-fits the frame while idle
overlay.hide()
overlay.style = .live   // red while sharing; .idle (blue) is the default
overlay.isLocked = true // click-through; the frame can no longer be grabbed
overlay.windowNumbers   // 4 panel window numbers, stable across show/hide
```

An explicit display id that is not connected makes `show(on:)` and
`apply(preset:on:)` do nothing (no state change, no `regionDidChange`). Without
an id, the last saved display still connected wins, then the display under the
mouse, then the first.

`FrameRegion.rect` is in AppKit global coordinates (bottom-left origin, points).
`regionDidChange` fires on first placement, on every drag step that changes the
rect and on each preset; identical regions are skipped.

## Persistence

One versioned blob under `RegionFrame.state.v1` in the defaults you pass:
`{ lastDisplayKey, frames: [displayKey: rect measured from the display origin] }`.
The display key is the display UUID (fallback `cg-<vendor>-<model>-<serial>`).
Saved on mouse-up, on `apply(preset:)` and on `show(on:)`, never on every drag
step. Nothing stored, undecodable data, or an implausible stored rect (non-finite,
empty or not on the display) falls back to the centre preset; geometry never
traps on NaN, infinite or out-of-range numbers.

The module never hard-codes a bundle id. The demo uses its own suite and the
tests use a unique throwaway suite each; neither touches `UserDefaults.standard`.

## Run the demo

```sh
swift build --package-path Packages/RegionFrame
D=Packages/RegionFrame/.build/debug/regionframe-demo
$D --list                                  # displays: id and frames
$D --display 1 --preset right --seconds 5  # a display id from --list (id=, not a position)
$D --display 1 --cycle-presets --seconds 4 # left, center, right, once per second
$D --display 1 --live --seconds 5          # red band and handles instead of blue
$D --display 1 --locked                    # click-through band, cannot be dragged
$D --display 1 --shape 4:3                 # 4:3 frame; also --shape free (default 16:9)
$D --display 1 --shape free --cycle-presets --seconds 4
$D --reset --display 1 --seconds 1         # forget saved regions first
$D                                         # run until Ctrl-C, drag by hand
```

Every region change prints the display id, global rect, local rect, and
`<shape>=ok|FAIL` (`16:9=`, `4:3=` or `free=`; free checks whole points and the
360 pt floor) and `inside=ok|FAIL`. The demo saves into the suite
`com.github.sv-tmueller.cropcast.regionframe-demo`; clear it with:

```sh
defaults delete com.github.sv-tmueller.cropcast.regionframe-demo
```

## Manual verification checklist

Run `regionframe-demo` (no `--seconds`) and check, on every connected display:

- [ ] `--list` shows every display with its id; `--cycle-presets` prints left/centre/right
      with `16:9=ok inside=ok` (ultrawide 5120x1440: three 2560x1440 slots).
- [ ] Dragging the band moves the frame; it stops at all four display edges.
- [ ] All 8 handles (4 corner brackets, 4 edge bars) resize and keep exactly
      16:9, stay inside the display, and stop at 640x360.
- [ ] Clicks, scrolling and typing inside the frame reach the app below it.
- [ ] Clicking or dragging the border does not take focus from the front app
      (its title bar stays active).
- [ ] Drag each of the four strips on the plain band (away from the handles),
      once slowly and once quickly. The whole frame moves and no strip comes
      loose.
- [ ] Ctrl+Cmd-drag each strip. The frame stays whole: it either stays put or
      moves as a whole, and no strip is resized.
- [ ] Drag a strip to the left, right and top screen edge and hold, also with
      Option held. No tiling preview appears, and on release the frame is whole
      and inside the display.
- [ ] Afterwards, re-run the band-move and all-8-handles lines above.
- [ ] The frame stays visible across app switches and Spaces and sits above the
      menu bar (place a preset that touches the top of the display).
- [ ] After a drag by hand, Ctrl-C and relaunch with `--display <id>`: the frame
      reappears at the dragged region.
- [ ] `--reset` then relaunch: the frame is centred.
- [ ] The four `windowNumbers` printed at startup match the border windows
      (they are what batch 2 excludes from capture), and no demo process is
      left running afterwards.
- [ ] `--display <id> --live --seconds 5` shows a red band and red handles; the
      same command without `--live` shows blue ones.
- [ ] In the app while sharing, the red border is visible on the source display
      and Teams viewers do not see it.
- [ ] `--display <id> --locked`: the band and handles cannot be dragged, and a
      click on the band reaches the window underneath it (it comes to the front).
- [ ] `--display <id> --locked --cycle-presets --seconds 4` still moves the frame
      left, centre, right while locked.
- [ ] Relaunch without `--locked`: the band can be dragged and resized again.
- [ ] Frame shapes. Without `--shape`, everything above still behaves as 16:9.
      Relaunch with `--display <id> --shape 4:3`: the frame is re-fitted to 4:3
      (same centre and height) and prints `4:3=ok inside=ok`.
- [ ] `--shape 4:3`: all 8 handles keep exactly 4:3, stay inside the display and
      stop at 640x480; `--cycle-presets` gives full-height 4:3 slots (ultrawide
      5120x1440: three 1920x1440 slots).
- [ ] `--shape free`: a corner handle changes width and height independently, an
      edge handle only its own dimension; nothing goes below 360 pt per side or
      leaves the display; prints `free=ok inside=ok`.
- [ ] `--shape free --cycle-presets`: the slots are full height and keep the ratio
      the frame had before (drag it to a non-16:9 shape first, then relaunch with
      `--shape free --preset left`).
- [ ] Switch 16:9 -> 4:3 -> free -> 16:9 by relaunching with `--shape` and no
      `--reset`: the frame stays on its display and visible each time.
