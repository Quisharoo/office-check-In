# Office Check-In

A macOS menu bar app that counts office days and recommends dates to meet your attendance target.

## Run

On Apple silicon with macOS 14 or later, unzip the [latest release](https://github.com/Quisharoo/office-check-In/releases/latest) and open `OfficeCheckIn.app`.

To build and run from source with Swift 5.9 or later, run these commands from the repository root.

```sh
./Scripts/package_app.sh
open dist/OfficeCheckIn.app
```

Open **Settings** from the menu bar app, enter your target percentage and press Return. For automatic check-ins, choose **Add Office**, grant location access and click **Start Monitoring**. To change a day's status manually, click an enabled date in the calendar to cycle through the options.

## Test

```sh
swift test --package-path mac/OfficeCheckInApp
```
