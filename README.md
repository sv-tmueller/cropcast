# CropCast

Share a 16:9 region of an ultrawide monitor as its own "screen" in Teams (or any
screen-sharing tool). CropCast creates a virtual display and mirrors the region
inside a movable frame onto it.

Status: in development. Design: `docs/superpowers/specs/2026-10-22-cropcast-design.md`.

## Requirements

- macOS 14+ (developed on macOS 26, Apple Silicon)
- Swift 6 toolchain (Command Line Tools are enough, no Xcode needed)

## Tests

    scripts/swift-test.sh <package-dir>

## Build and run

    make test    # unit tests (scripts/swift-test.sh .)
    make app     # build and sign build/CropCast.app
    make clean   # remove build/
    open build/CropCast.app

`swift run CropCast` also works for a quick check; it is not a signed bundle,
so use the `.app` for anything involving permissions, and Launch at login is
unavailable there. CropCast shows a Dock icon by default (see "Settings"
below). The menu bar icon (a dashed rectangle; while
sharing is live, the dashed rectangle with a record badge in red) offers Start/Stop Sharing,
Show/Hide Frame, a checkable Lock Frame item, a Display submenu (the connected
displays, one checked), a Presets submenu (Left, Center, Right), Edit Snap
Layout… (only while window snapping is on), Settings… and Quit. The global hotkey Control-Option-Command-F triggers the same action as
Show/Hide Frame. For how to share a region in Teams, see "Using CropCast with
Teams" below.

## Settings

Open the Settings window from the menu bar menu (Settings…), the app menu
(Command-comma), or a click on the Dock icon. Opening it again brings the same
window to the front.

- **Show in Dock** (on by default): shows or hides the Dock icon at once, no
  relaunch needed. The menu bar icon stays either way. With the Dock icon
  shown, the app menu holds Settings… and Quit CropCast, and the File menu
  holds Close Window (Command-W, closes the Settings window).
- **Launch at login**: starts CropCast when you log in. It uses the macOS login
  item of the running app, so it works from any `CropCast.app` and registers
  that copy's path: use the one in `/Applications` (`make install`), not
  `build/CropCast.app`. Under `swift run` the switch is disabled. The switch
  is off until you turn it on; turning it on registers CropCast with macOS,
  which may post a "Login Item Added" notification. If macOS asks for
  approval, the row offers "Open Login Items…". If macOS refuses, the text
  under the switch says why (description, error domain and code). The switch
  always shows the real system state, so a change made in System Settings >
  General > Login Items appears when the Settings window regains focus. Every
  status read and register or unregister call is logged:
  `/usr/bin/log show --last 10m --style compact --predicate 'subsystem == "com.github.sv-tmueller.cropcast"'`
  (use the full path: in zsh a bare `log` is a shell builtin).
- **Lock frame** (off by default): while on, the frame cannot be grabbed with
  the mouse. Clicks and drags on the border go through to the window underneath.
  Presets, the Display submenu and Show/Hide Frame still work. The same switch
  is the Lock Frame item in the menu bar menu: the two always show the same
  state, also while the Settings window is open. The choice is saved
  (`CropCast.lockFrame`) and survives a relaunch.
- **Frame rate** (30 fps by default): 30 or 60 fps for the capture. 30 fps is
  meant to lower the GPU load while sharing (WindowServer does the capturing
  and the compositing of the extra display); that is a hypothesis, nothing has
  measured it yet. A change applies from the next Start
  Sharing; a session that is already running keeps its rate. The choice is
  saved (`CropCast.captureFramesPerSecond`) and survives a relaunch.

The Snapping tab (General | Snapping | About) holds window snapping, which is
off by default (design:
`docs/superpowers/specs/2026-12-15-cropcast-window-snapping-design.md`):

- **Snap windows to zones** (`CropCast.snapEnabled`): while you drag a window
  of another app and hold the snap key, the zones of the screen under the
  pointer appear; dropping the window fills the zone under the pointer.
  Turning the switch on asks for the Accessibility permission (the system
  prompt) the first time; CropCast never asks at launch or while the switch is
  off. While the permission is missing the switch stays on, nothing snaps and
  the status row says what to do. A grant is noticed without a relaunch, when
  Settings becomes key and every few seconds meanwhile.
- **Hold while dragging** (`CropCast.snapModifier`): Shift (default), Control,
  Option or Command. A change applies at the next drag.
- **Accessibility**: "Allowed", or "Not allowed" with the button "Open
  Accessibility Settings…".
- **Edit layout on screen…** (also "Edit Snap Layout…" in the menu bar menu,
  only while snapping is on): opens the layout editor on every physical
  screen. Done saves every screen (`CropCast.snapLayouts`, keyed by display),
  Cancel or Esc changes nothing. A screen without a layout shows "No layout
  yet" here, no zones, and the virtual display never gets zones or an editor.

The Settings window is one of CropCast's own windows, so it is excluded from
capture like CropCast's other windows. The snap zone panels and the layout
editor are too: they are windows of CropCast, which the capture filter
excludes by application. Known limit: on the fallback capture path (CropCast
is not listed as an app, so its windows are excluded one by one when a share
starts) an editor opened after a share started is not excluded, and neither
are snap windows created when snapping is turned on during a share.

## Stable code signing

macOS binds the Screen Recording permission to the app's code signature. An
ad-hoc signature changes on every build, so the grant is lost each time. To
keep it, sign with a stable certificate. Run once:

    make signing-cert

This creates `CropCast Self-Signed` (RSA 2048, valid 10 years) in your login
keychain and trusts it for code signing only. macOS asks once for your
password or Touch ID to change the trust setting; no sudo is needed. Running
it again changes nothing. If you cancelled the prompt, running it again only
asks for trust and does not create a second certificate. An expired or
ambiguous certificate is reported together with how to remove it; the script
never deletes keychain items itself.

Verify: `security find-identity -v -p codesigning` lists
`CropCast Self-Signed`.

Manual fallback (Keychain Access), if you prefer not to use the script:

1. Open Keychain Access, then Certificate Assistant, then Create a Certificate.
2. Name: `CropCast Self-Signed`. Identity Type: Self Signed Root.
   Certificate Type: Code Signing. Create it.
3. Open the certificate, expand Trust and set Code Signing to Always Trust.
4. Verify: `security find-identity -v -p codesigning` lists
   `CropCast Self-Signed`.

`make app` picks this certificate up automatically. To use another identity,
set `CROPCAST_SIGN_IDENTITY` (a certificate name or SHA-1, or `-` for ad-hoc);
the build fails if signing with it fails. Without any identity the script signs
ad-hoc and prints a warning.

After changing the signing identity, reset the stale grant:

    tccutil reset ScreenCapture com.github.sv-tmueller.cropcast

Manual verification (`make signing-cert`):

- [ ] `make signing-cert`, then Cancel at the trust dialog: exits nonzero with
      a retry hint; `security find-identity -p codesigning` shows one
      `CSSMERR_TP_NOT_TRUSTED` entry.
- [ ] `make signing-cert` again: only the trust dialog appears, no second
      certificate; approve it. Exits 0 and prints the SHA-1, and
      `security find-identity -v -p codesigning` lists `CropCast Self-Signed`.
- [ ] `make signing-cert` a third time: prints "already set up", exits 0, no
      dialog. Keychain Access (login, search "CropCast") shows one certificate
      and one key.
- [ ] `make app`: reports signing with `CropCast Self-Signed`, shows no
      "codesign wants to access key" dialog, and `codesign --verify --strict
      build/CropCast.app` exits 0. `codesign -dv build/CropCast.app 2>&1` shows
      `Authority=CropCast Self-Signed` and no `Signature=adhoc`.
- [ ] `make install`: prints no ad-hoc note (this checks that the note stays
      silent on a signed build). Reset the grant once, `make install` again:
      Start Sharing works without the permission alert.
- [ ] `ls -d "$TMPDIR"/cropcast-cert.*` matches nothing.

## Using CropCast with Teams

### Install

    make install      # build, sign, copy CropCast.app to /Applications
    make uninstall    # remove it again

`make install` replaces an older copy and quits a running CropCast only if it
runs from the bundle being replaced. Set `CROPCAST_INSTALL_DIR` to install
somewhere else (default `/Applications`); the directory must already exist and
be writable, and neither command uses `sudo`:

    CROPCAST_INSTALL_DIR="$HOME/Applications" make install

`make uninstall` only looks in `CROPCAST_INSTALL_DIR` (default
`/Applications`), so a copy installed into a custom directory needs the same
variable to be removed:

    CROPCAST_INSTALL_DIR="$HOME/Applications" make uninstall

The install ends with an `open "<path>"` line to launch the app. `make
uninstall` on a machine without CropCast reports "not installed" and succeeds.
If the build was signed ad-hoc, `make install` prints a Screen Recording
re-grant note; see "Screen Recording permission" below.

### Screen Recording permission

CropCast copies a region of your screen onto a virtual display, and macOS only
allows that after you grant Screen Recording access. The first time you choose
Start Sharing without it, CropCast shows "CropCast needs Screen Recording
permission" and starts nothing. The alert has three buttons:

- **Open System Settings** requests access and opens the Screen Recording pane.
  Switch CropCast on under Privacy & Security > Screen & System Audio
  Recording, then reopen CropCast and choose Start Sharing again.
- **Reset & Grant Again** is for a stale grant: System Settings already shows
  CropCast switched on, but Start still shows the alert (typical after an
  ad-hoc rebuild). It runs `tccutil reset ScreenCapture` for CropCast's bundle
  identifier, then requests access and opens the pane. Switch CropCast on, then
  Quit & Reopen when macOS offers it, and choose Start Sharing again. If the
  reset fails (for example when CropCast runs unbundled), an alert "Could not
  reset Screen Recording permission" gives the cause and the manual command,
  and nothing else happens.
- **Cancel** does nothing.

macOS ties the grant to the app's code signature. An ad-hoc signature changes
on every build, so the grant is lost after each rebuild or reinstall. To keep
it, sign with a stable certificate (see "Stable code signing" above). After a
re-sign or an ad-hoc build, choose Reset & Grant Again in the alert, or reset
the stale grant by hand and grant it again:

    tccutil reset ScreenCapture com.github.sv-tmueller.cropcast

### Sharing a region

1. Open CropCast (menu bar icon, plus a Dock icon unless you turned it off in
   Settings) and choose **Start Sharing**.
   The item reads "Starting…" while the session comes up, then "Stop Sharing".
   From "Starting…" until the session has fully stopped, the frame turns red and
   the menu bar icon shows the dashed rectangle with the record badge in red;
   both are back to normal (blue frame, plain dashed rectangle) when idle, also after a failed Start. Red
   means the CropCast session is live: macOS gives no way to tell whether Teams
   is actually viewing it.
   Start creates the CropCast virtual display, opens a full-screen mirror of
   the region on it, shows the frame on your source display and starts
   capturing the frame's region. If any step fails, everything already started
   is undone and an alert "Sharing did not start" names the step.
2. The source display is the one checked in **Display**, if it is still
   connected, else the widest connected display. Choose a display there while
   not sharing: the frame moves to it (and is shown if it was hidden), and the
   choice is kept across launches. The submenu is greyed out during a session.
   It never lists the CropCast virtual display.
3. Position the frame over what you want to share. Dragging or resizing it, or
   choosing Presets > Left, Center or Right (applied on the source display),
   updates the shared region live. Viewers never see the
   frame border in either color, because capture excludes CropCast's own
   windows.
4. The hotkey Control-Option-Command-F shows or hides the frame at any time,
   like Show Frame / Hide Frame in the menu.
5. In Teams, open the Share picker and choose the CropCast screen. It is a
   screen entry and may be listed as "Screen N".
6. When done, choose **Stop Sharing** ("Stopping…" while it winds down). Stop
   ends the capture, closes the mirror, removes the virtual display and hides
   the frame (blue again if you show it). Quitting CropCast does the same.

### Troubleshooting

- **No permission:** the alert appears on every Start until Screen Recording
  is granted. Grant it in System Settings, reopen CropCast and start again. If
  it was working before a rebuild or reinstall, the signature changed; choose
  Reset & Grant Again in the alert (or run the `tccutil reset` command above),
  or sign with a stable certificate.
- **The screen is not listed in Teams:** the CropCast screen exists only
  during a session, so look for it once the menu reads "Stop Sharing". Wait
  out "Starting…", check that no "Sharing did not start" alert appeared, then
  reopen Teams' Share picker. The entry may be named "Screen N", so do not
  look only for "CropCast".
- **The share is black or stops updating:** check that the permission is
  granted for the current signature (see "No permission"). If Screen Recording
  is revoked while sharing, the capture stops but the menu still says "Stop
  Sharing"; reacting to that is not handled yet. Choose Stop Sharing, fix the
  permission and start again.
- **The frame is on the wrong display:** stop sharing if needed, then choose
  Display > the display you want (it is named as in System Settings > Displays).
  The frame moves there and the next Start uses it. If the chosen display is
  unplugged, the widest connected display is used and checked; the choice
  applies again when it is back.
- **Not handled yet:** sleep/wake and a display connecting, disconnecting or
  changing mode. If a session misbehaves after one of these, choose Stop
  Sharing and start again.
- **Launch at login is greyed out:** it is greyed out only when CropCast is
  not running as an `.app` (for example under `swift run` or
  `.build/debug/CropCast`). Run the installed `CropCast.app` (`make install`).
  An installed app that was never registered shows an enabled, off switch.

### Teams test checklist

- [ ] `make install` puts CropCast.app in place and
      `open /Applications/CropCast.app` launches it (menu bar icon and Dock
      icon).
- [ ] Start Sharing without Screen Recording permission shows the permission
      alert and starts nothing; "Open System Settings" opens the Screen
      Recording pane.
- [ ] With a stale grant (Settings shows CropCast on, Start still shows the
      alert), "Reset & Grant Again" shows the macOS prompt and opens the pane
      with CropCast off; after switching it on and reopening CropCast, Start
      Sharing works without Terminal. "Cancel" does nothing.
- [ ] After granting and reopening CropCast, Start Sharing reads "Starting…",
      then "Stop Sharing", and the frame appears on the source display.
- [ ] Teams' Share picker lists the CropCast screen (possibly "Screen N");
      sharing it shows the framed region live, including the cursor.
- [ ] Display lists each connected display by name (never CropCast) with the
      source checked; choosing the other display moves the frame there, and
      Teams shows that display's content after Start Sharing. The submenu is
      greyed out while sharing.
- [ ] The Display submenu is greyed out during "Starting…" and "Stopping…" as
      well, and enabled again once the menu reads "Start Sharing".
- [ ] The Display choice survives a relaunch: choose the non-default display,
      quit CropCast, open it again; that display is checked and Show Frame
      puts the frame on it.
- [ ] Unplugging the chosen display falls back to the widest connected display
      (checked, and used by Start Sharing); plugging it back returns the choice
      without choosing again.
- [ ] The old preference is ignored when nothing is chosen: choose the narrower
      display, then read its UUID with
      `defaults read com.github.sv-tmueller.cropcast CropCast.chosenSourceDisplayKey`
      and quit CropCast. Run
      `defaults delete com.github.sv-tmueller.cropcast CropCast.chosenSourceDisplayKey`
      and
      `defaults write com.github.sv-tmueller.cropcast CropCast.lastSourceDisplayKey -string <that UUID>`,
      then open CropCast. The widest display is checked.
- [ ] Dragging and resizing the frame, and the Left, Center and Right presets,
      change what Teams shows; the frame border is not visible to viewers.
- [ ] Control-Option-Command-F hides and shows the frame.
- [ ] Stop Sharing ("Stopping…", then "Start Sharing") ends the share, and the
      CropCast screen disappears from the picker.
- [ ] Start again, then Quit while sharing; the virtual display is gone
      afterwards: `system_profiler SPDisplaysDataType | grep -c CropCast`
      prints 0.
- [ ] `make uninstall` removes the app; a second run prints "not installed".
- [ ] The frame is blue while idle, red during "Starting…", "Sharing" and
      "Stopping…", and blue again after Stop Sharing.
- [ ] After a failed Start the frame is blue: show the frame, revoke Screen
      Recording (or use a build without the grant), choose Start Sharing; the
      permission alert appears and the visible frame is blue, not red.
- [ ] Hiding and showing the frame (menu or hotkey) during a share keeps it
      red; choosing a Display or a Preset while idle keeps it blue.
- [ ] Teams viewers see no border, red or blue.

## Manual verification (app shell)

- [ ] `make app` succeeds; `codesign -dv build/CropCast.app` shows
      `Identifier=com.github.sv-tmueller.cropcast`.
- [ ] `codesign --verify --strict build/CropCast.app` exits 0.
- [ ] `open build/CropCast.app` (first run: `defaults delete
      com.github.sv-tmueller.cropcast CropCast.showInDock`): icons appear in
      the menu bar and the Dock, and no app window opens. The app menu holds
      Settings… (Command-comma) and Quit CropCast (Command-Q); the File menu
      holds Close Window (Command-W).
- [ ] After `make install`, Finder shows the CropCast icon (not the generic app
      icon) for `/Applications/CropCast.app`; if stale, `touch` the app and
      `killall Finder`.
- [ ] Opening the menu shows Start Sharing, Show Frame, Lock Frame, Display
      (the connected displays), Presets (Left, Center, Right), Settings… and
      Quit CropCast.
- [ ] Pressing Control-Option-Command-F changes the menu label between
      Show Frame and Hide Frame (check by reopening the menu).
- [ ] Clicking Show Frame / Start Sharing flips the label on next open.
- [ ] Quit CropCast (or Command-Q with the menu open) terminates the app.
- [ ] While sharing is live ("Starting…" to "Stopping…"), the menu bar shows
      the dashed rectangle with the record badge in red; when idle, the plain
      dashed rectangle, unchanged. The rectangle follows the menu bar, the badge
      stays red.
- [ ] Black wallpaper while live: the rectangle is as bright as the idle icon
      and the badge is red.
- [ ] White wallpaper while live: the rectangle is dark and the badge is red.
- [ ] Cross-check: system Light with a black wallpaper, and system Dark with a
      white wallpaper. The rectangle still contrasts with the menu bar (this
      confirms the status button follows the menu bar, not the system setting).
- [ ] Switching Light/Dark or the wallpaper while live redraws the icon without
      a restart.
- [ ] The idle icon looks the same as before.
- [ ] The live icon is readable with the menu open.
- [ ] Secondary display: note what you see. The live icon may not dim in an
      inactive menu bar the way template icons do; dimming is not required.

## Manual verification (Settings)

Run these from the `/Applications` copy after `make install`, because launch at
login registers the running bundle's path.

- [ ] Settings… in the menu bar menu opens the window; choosing it again, a
      Dock icon click, or Command-comma brings the same window to the front
      and never opens a second one, also while sharing.
- [ ] During a share, Settings opens on a physical display (never on the
      CropCast virtual display) and Teams viewers do not see it.
- [ ] Show in Dock off: the Dock icon goes at once, Settings stays open and in
      front, and the menu bar menu still works. After a relaunch there is
      still no Dock icon, and Settings… still opens the window in front.
- [ ] Show in Dock on again: the Dock icon appears at once, and the app menu
      (Settings…, Quit CropCast) and the File menu (Close Window) show once
      CropCast is active.
- [ ] Command-W with Settings key closes the Settings window, with Show in
      Dock on and with it off. Settings… then opens the same window again with
      its switches unchanged.
- [ ] During a share, Command-W in Settings closes only the Settings window:
      the frame, the mirror and the session keep running.
- [ ] With Show in Dock on and CropCast active, File > Close Window is enabled
      while Settings is key and disabled when no closable window is key.
- [ ] Launch at login is enabled and off on first use, with no note. Turning
      it on keeps it on, and System Settings > General > Login Items lists
      CropCast; turning it off removes the entry. A change made in System
      Settings shows when Settings regains focus, with no stale note. After
      logging out and in with it on, CropCast is running. Under `swift run`
      the switch is disabled with a note.
- [ ] Quit and reopen CropCast: the switch matches System Settings.
- [ ] After turning Launch at login on,
      `/usr/bin/log show --last 10m --style compact --predicate 'subsystem == "com.github.sv-tmueller.cropcast" AND category == "login-item"'`
      shows `register start`, `register ok`, then a status read of `enabled`
      (before the first registration the reads show `notFound`, raw 3). If
      macOS refuses to register, the text under the switch gives the
      description, domain and code, and the log shows the matching error line.
- [ ] Lock frame is off on first use (`defaults delete
      com.github.sv-tmueller.cropcast CropCast.lockFrame` resets it). Turning
      it on in Settings checks Lock Frame in the menu bar menu; choosing Lock
      Frame in the menu flips the switch in an open Settings window. Both
      directions, repeatedly.
- [ ] With the frame shown and locked, a click or drag on the band, the corner
      brackets and the edge bars does nothing to the frame, and the click
      reaches the window underneath it. Presets Left/Center/Right and the
      Display submenu still move the frame. While sharing, locking and
      unlocking does not change the shared image or make the frame flicker.
- [ ] After unlocking, the band, the corner brackets and the edge bars can be
      dragged again.
- [ ] Quit and reopen CropCast while locked: Lock Frame is still checked, the
      Settings switch is on and the frame is still click-through. After
      `defaults delete` as above, a relaunch starts unlocked.
- [ ] Frame rate shows 30 fps on first use (`defaults delete
      com.github.sv-tmueller.cropcast CropCast.captureFramesPerSecond` resets
      it) with the caption "A change applies from the next Start Sharing."
      Start Sharing captures at 30 fps. Choosing 60 fps while sharing leaves
      the running session at 30 fps; after Stop and Start Sharing it captures
      at 60 fps. Quit and reopen CropCast: the picker still shows 60 fps.
- [ ] After Start Sharing,
      `/usr/bin/log show --last 10m --style compact --predicate 'subsystem == "com.github.sv-tmueller.cropcast" AND category == "session"'`
      shows `capture built at 30 fps` (`60` after choosing 60 fps and starting
      again). Choosing 60 fps while a session runs adds no new line until the
      next Start Sharing.
- [ ] Measure the GPU load of a share at 30 fps and at 60 fps (for example
      Activity Monitor > GPU History, WindowServer). If 30 fps shows no drop,
      remove the "meant to lower the GPU load" sentence under Frame rate and
      consider changing the default back to 60.
- [ ] Quit CropCast from the app menu while sharing tears the session down:
      `system_profiler SPDisplaysDataType | grep -c CropCast` prints 0.

## Manual verification (window snapping)

Run from the `/Applications` copy after `make install`, with a Mac that has an
ultrawide and, ideally, a second screen. Reset with `defaults delete
com.github.sv-tmueller.cropcast CropCast.snapEnabled` (and `CropCast.snapModifier`,
`CropCast.snapLayouts`).

- [ ] Settings shows General | Snapping | About. Snapping has "Snap windows to
      zones" (off), "Hold while dragging" (Shift), the Accessibility status and
      "Edit layout on screen…" (disabled while the switch is off). The menu bar
      menu has no "Edit Snap Layout…".
- [ ] Fresh install: no Accessibility prompt at launch or until "Snap windows
      to zones" is turned on (the package never asks; the demo does, on
      purpose). With it off, Shift-drag of a window shows nothing.
- [ ] Turn the switch on without the permission: the system prompt appears,
      the switch stays on, the status says "Not allowed" with "Open
      Accessibility Settings…". Grant CropCast there: within a few seconds
      (or when Settings becomes key) the status says "Allowed" and snapping
      works, with no relaunch.
- [ ] Shift-drag a Safari window on the ultrawide: zones show on that screen
      only, the hovered zone is blue, release fills it with a small gap. A
      drag without Shift behaves as before.
- [ ] Changing the key in Settings to Option works without a relaunch (the
      watcher reads `modifier` at each event); Shift no longer shows zones.
- [ ] With the switch on, the menu bar menu has "Edit Snap Layout…" (after
      Presets); turning the switch off removes it and the zones.
- [ ] "Edit Snap Layout…" and "Edit layout on screen…" open the editor on every
      physical screen at once (never on the CropCast virtual display while a
      share runs). Split, merge, drag a line to a third, Done: the next drag
      uses the new layout and a relaunch keeps it.
- [ ] Esc or Cancel changes nothing, on every screen. Merge until one zone is left,
      then Done removes that screen's layout; Settings lists the screen as "No
      layout yet" and dragging over it shows no zones.
- [ ] Cmd-, and Cmd-Q do nothing while the editor is open (the app's main menu
      must not open Settings or quit underneath it).
- [ ] During a Teams share of the frame region, Shift-drag a window inside the
      region: viewers never see the zones. Open the editor while sharing:
      viewers never see it either (application exclusion in the capture
      filter; on the fallback capture path an editor opened after the share
      started is not excluded, see "Settings").
- [ ] While sharing, the virtual display never shows zones and a window on it
      is not snapped.
- [ ] Unplug or plug a screen while the editor is open: the editor closes as
      Cancel. After plugging a screen in, Shift-drag over it uses its stored
      layout (none if it has none).
- [ ] The log shows the controller's lines:
      `/usr/bin/log show --last 10m --style compact --predicate 'subsystem == "com.github.sv-tmueller.cropcast" AND category == "snap"'`.
