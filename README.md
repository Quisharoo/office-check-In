# office check in

A macOS menu bar app that counts office days and suggests which days to go in to meet your target.

## Run

On Apple silicon with macOS 14 or later, download the latest zip from [Releases](https://github.com/Quisharoo/office-check-In/releases), unzip it and open `OfficeCheckIn.app`.

If macOS blocks the downloaded app, build from source. Run these commands from the repository root with Swift 5.9 or later.

```sh
./Scripts/package_app.sh
open dist/OfficeCheckIn.app
```

Open **Settings** from the menu bar app, enter your target percentage and press Return. For automatic check-ins, choose **Add Office**, grant location access and click **Start Monitoring**. To change a day's status manually, click an enabled date in the calendar to cycle through the options.

## Test

```sh
swift test --package-path mac/OfficeCheckInApp
```

## license

MIT, see [LICENSE](LICENSE).
