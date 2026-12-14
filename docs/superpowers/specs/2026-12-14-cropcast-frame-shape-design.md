# CropCast frame shape: 16:9, 4:3 and free

Date: 2026-12-14. Status: approved by the owner (approach A); the Teams
assumption below is not tested yet.
Builds on `2026-10-22-cropcast-design.md`,
`2026-10-23-cropcast-live-frame-design.md` and
`2026-12-14-cropcast-settings-tabs-design.md`.

## Intent

The frame is always 16:9 today. The owner wants to share regions in other
shapes too: 4:3, or any shape ("free"). Teams viewers must see exactly the
frame, without cropping and without black bars.

## Goals

- A frame shape setting: **16:9**, **4:3**, **Free**. Remembered across
  launches.
- The virtual screen Teams shares has the frame's shape, so the picture
  fills it exactly.

## Non-goals

- Changing the shape during a share (approach A, below).
- Other fixed ratios (1:1, 9:16, 21:9). Free covers them.
- Keeping aspect ratio with a modifier key in Free mode.

## Anti-goals

- Cropping or black bars in what Teams shows.
- A share that drops or blinks because the frame was touched.
- Breaking today's 16:9 behaviour: exact 16:9 steps, the 640x360 floor,
  Left / Center / Right presets, restore per display.

## Approaches

- **A. Virtual screen matches the frame; shape is fixed once sharing
  starts (chosen by the owner).** No bars, no crop. The frame can still be
  moved during a share, not reshaped.
- B. Virtual screen stays 16:9, frame shown inside with bars. Free reshaping
  during a share, but bars and a smaller image. Rejected by the owner.
- C. Recreate the virtual screen on every shape change. Rejected: Teams
  would likely drop or blink the share each time.

## Decisions

Marked **(owner)** or **(call)**.

### Choosing the shape

- **(owner)** 16:9 / 4:3 / Free.
- **(call)** A "Frame shape" picker in Settings > General and a
  "Frame Shape" submenu in the menu bar menu (like Lock frame, both stay in
  sync). Both are disabled while starting, sharing or stopping, like the
  Display submenu.
- **(call)** Stored in UserDefaults in the style of the existing settings;
  default 16:9.

### Frame behaviour (RegionFrame)

- **(call)** 16:9 keeps today's exact `16k x 9k` steps, floor 640x360.
- **(call)** 4:3 uses exact `4k x 3k` steps, floor 640x480.
- **(call)** Free: corner handles resize width and height independently,
  edge handles one dimension; whole points; floor 360 pt per side; never
  leaves the display.
- **(call)** Presets Left / Center / Right: full display height on that
  third, in the chosen shape. In Free mode they keep the frame's current
  ratio at full height (clamped to the display width).
- **(call)** Switching shape while idle keeps the frame's centre and
  height, recomputes the width, then clamps (shrinking if needed).
- **(call)** A restored rect that does not match the current shape is
  re-fitted the same way as a shape switch.

### What Teams sees (VirtualDisplay, app)

- **(call)** The virtual screen is created at Start with a pixel size from
  the frame: height 1440, width = 1440 x frame ratio; if that is wider than
  2560, width 2560 and height = 2560 / ratio. Both rounded to even numbers,
  minimum 360 per side. 16:9 gives 2560x1440 (unchanged), 4:3 gives
  1920x1440.
- The capture output (`CaptureSettings` width and height) uses the same
  size, so the mirror fills the screen without crop.
- The shape and the virtual screen size do not change until the share
  stops.

## Unverified assumption: test first (owner)

Teams may treat a non-16:9 shared screen differently (its own bars,
scaling, or refusal). Before the app wiring is built, the owner creates a
1920x1440 and an odd-sized (for example 2000x1100) virtual screen with
`vdisplay-demo` and shares each in a real Teams call.

- Pass: Teams shares both and viewers see them in full.
- Teams adds bars but shares: acceptable, note in the README.
- Teams refuses non-16:9: stop and bring it back to the owner.

## Work packages

1. **VirtualDisplay: configurable size** (`Packages/VirtualDisplay`).
   `start(width:height:)` with today's size as default; `vdisplay-demo
   --size WxH` for the Teams test.
2. **RegionFrame: frame shapes** (`Packages/RegionFrame`). Shape type,
   geometry for the three shapes, a shape property on the overlay, demo.
3. **Owner: the Teams test** above, after 1.
4. **App wiring** (root package, after 1-3 and after the settings tabs).
   Setting, menu submenu, Settings picker, the size rule as a pure tested
   function in `CropCastCore`, virtual screen and capture size at Start,
   disabled while sharing, `docs/architecture/overview.md` no longer says
   "16:9 region".

## Left to the builder

- Type names (keep the module-unique naming, like `RegionPreset`).
- How the geometry is generalised (ratio steps vs. free clamp) as long as
  the 16:9 tests keep passing unchanged.

## Manual verification (owner)

- [ ] 16:9 behaves exactly as before.
- [ ] 4:3: frame resizes in 4:3, Teams shows a 4:3 screen without bars.
- [ ] Free: any shape, Teams shows it without crop.
- [ ] Shape picker and submenu are disabled while sharing.
- [ ] Shape is remembered after relaunch.
