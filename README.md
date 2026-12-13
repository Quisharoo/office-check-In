# office check in

A macOS menu bar app that counts office days and suggests which days to go in to meet your target.

## use

Needs an Apple silicon Mac on macOS 14 or later. Install with Homebrew into `~/Applications`, which needs no admin rights:

```sh
brew tap quisharoo/office-check-in https://github.com/Quisharoo/office-check-In
mkdir -p ~/Applications
brew install --cask --appdir="$HOME/Applications" quisharoo/office-check-in/office-check-in
xattr -cr ~/Applications/OfficeCheckIn.app
open ~/Applications/OfficeCheckIn.app
```

To upgrade, run `brew update`, then the same commands with `brew upgrade` in place of `brew install`.

The app is not notarized, so `xattr -cr` is needed after every install or upgrade, or macOS refuses to open it.

On a work Mac where `sudo` is blocked: if an older copy sits in `/Applications`, Homebrew fails when it tries to remove it. Instead, download the latest zip from [Releases](https://github.com/Quisharoo/office-check-In/releases), unzip it into `~/Applications`, and run the `xattr` and `open` lines above.

Add your offices in Settings and allow location access. On a weekday, the app marks you in office when you enter an office's radius. Mark PTO, sick days, exempt days and public holidays yourself. Those days don't count against you.

Quarters follow a fiscal year that starts on 1 February: Q1 is Feb to Apr, Q4 is Nov to Jan. If your employer uses calendar quarters, use the month view.

Your attendance log and offices stay on your Mac in `UserDefaults`. Nothing syncs.

## how it works

- Attendance and suggestions come from one function set, `FlexLogic`, that takes the log and a calendar and touches nothing else. The percentage and the plan count the same eligible days, so they can't disagree, and the tests run them against a fixed Dublin calendar with no location or UI.
- Check-in uses macOS region monitoring (one geofence per office, up to 20), plus a one-off location check at launch and on wake. Monitoring stops once today is marked, so the app doesn't keep tracking you for the rest of the day.

## develop

```sh
swift test --package-path mac/OfficeCheckInApp
```

To run the app from source, `./Scripts/package_app.sh` builds and ad-hoc signs `dist/OfficeCheckIn.app`. `VERSION` is the only place the version lives: packaging stamps it into the app's `Info.plist`. `./Scripts/release.sh` publishes a release from `VERSION` and rewrites the Homebrew cask. It refuses to run if the `v<VERSION>` tag already exists, so bump `VERSION` first.

## license

MIT, see [LICENSE](LICENSE).
