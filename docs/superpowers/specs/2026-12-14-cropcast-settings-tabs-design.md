# CropCast settings tabs and donate button

Date: 2026-12-14. Status: approved by the owner (short design).
Builds on `2026-10-23-cropcast-settings-design.md` and the self-update
design `2026-11-18-cropcast-self-update-design.md` (PR #53).

## Intent

CropCast is used on more than the owner's Mac. The owner wants room in
Settings for more than the three General switches, starting with an
update button and a way for people to donate.

## Goals

- The Settings window gets two tabs: **General** and **About**.
- General holds today's switches unchanged: Show in Dock, Launch at login,
  Lock frame.
- About shows the app version, reserves the place of the Updates section
  from the self-update design, and has a "Support CropCast" part with a
  Donate… button.

```
[ General ]  [ About ]

About
  CropCast 0.1.0
  Updates            (filled by the self-update work package 3)
  Support CropCast
    CropCast is free. If it saves you time, you can buy me a coffee.
    [Donate…]
```

## Non-goals

- A stop-gap update button (for example one that only opens the release
  page). The real one arrives with the self-update work package 3.
- Choosing the donation provider now.
- In-app payments of any kind.

## Anti-goals

- The app sending anything about the user when Donate… is used. The button
  only opens the URL in the default browser.
- A Donate button that leads nowhere.

## Approaches

1. **Two tabs, donate now, updates later (chosen).** Ships independently
   of the self-update preflight; the Updates section slots into About later.
2. **Two tabs plus an interim "Check for updates" link to the releases
   page.** Rejected: built twice, and the real updater is already designed.
3. **Keep one page, add sections.** Rejected: the owner asked for tabs, and
   the page grows with every feature.

## Decisions

- **(call)** Donation provider: Ko-fi is recommended (no fee on one-off
  tips, supporters can pay by PayPal or card); PayPal.me shows the owner's
  real name, Buy Me a Coffee keeps a share, GitHub Sponsors needs an
  application. The owner decides; fees to be checked at sign-up.
- **(call)** The donate URL is one constant. While it is empty the Donate…
  button and its text are hidden, so the tabs can ship before a provider is
  chosen.
- **(call)** Until the self-update work lands, About shows no update
  controls at all (not a placeholder text).
- Version shown is `CFBundleShortVersionString`; a run outside a bundle
  shows "development".

## Left to the builder

- SwiftUI structure (`TabView` with the existing grouped `Form`s), names,
  and window sizing so switching tabs does not jump awkwardly.
- Where the URL constant lives (a pure, tested helper in `CropCastCore`
  deciding whether the button shows).
- Optional, separate PR: `.github/FUNDING.yml` for a Sponsor button on the
  repository page, once the provider is chosen.

## Manual verification (owner)

- [ ] Settings opens on General; all three switches behave as before.
- [ ] About shows the right version.
- [ ] With the URL empty, no Donate button; with it set, Donate… opens
      the page in the browser.
