# WindowSnap

The pure layout model behind window snapping (design:
`docs/superpowers/specs/2026-12-15-cropcast-window-snapping-design.md`, work
package 1). It imports only `Foundation` (plus `CoreGraphics` behind
`#if canImport(CoreGraphics)`, which macOS needs for `CGRect`): no AppKit, no
windows, no events. The drag watcher, window mover, overlays and editor are
separate packages that build on these types.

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

The root package does not depend on this package yet, so the root
`swift test` in CI does not build it.

## Manual verification

Pure logic only, so there is nothing to click through. Once on a Mac, run the
macOS command above and confirm it passes; the app-level checks (zones on
screen, snapping, editor) belong to the packages and wiring that follow.
