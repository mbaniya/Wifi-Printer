# WiFi Printer · native visual review

[Draft 14](https://github.com/mbaniya/Wifi-Printer/pull/14) targets development/integrated-preview from feature/mobile-visual-review. The [app revision](https://github.com/mbaniya/Wifi-Printer/commit/5757732d1ea973c2064baa0e4f062b48a1d013ca) retains 0.9.0 beta 1 build 6. No version bump, signing for distribution or production release.

## What changed between builds

Android is on the left and iOS on the right. The first row shows [earlier Android](https://github.com/mbaniya/Wifi-Printer/actions/runs/50818932803) and [earlier iOS](https://github.com/mbaniya/Wifi-Printer/actions/runs/50818406046) captures from this branch. The second row shows the reviewed builds. No original installed build screenshot was available for this comparison.

![Earlier and corrected native Home screens](iterations.jpg)

The Android layout used a single column at normal compact widths. The new sizing keeps two columns on the compact test device and allows a scrolling list at enlarged text sizes. The iOS simulator showed empty illustration areas. Loading the images explicitly with a system symbol fallback restored all five illustrations. A launcher timeout also interfered with Android capture. The later Android run checks the foreground app.

## Comparing with the approved designs

Each board has the design above and native screenshots below. These are separate test launches using sample data. Office Printer is a fixture. Selected means a profile is chosen. A green Ready label would imply connectivity we have not verified.

### Android light

The illustrated banner, four actions and navigation match the design structure. The three-page preview has a smaller document, text page controls and an editable range. Print stays visible. The corner drag shows a magnifier. The extra reset, filter and back rows leave less room for the scan than the reference.

![Android light](android-light.jpg)

### iPhone light

The four illustrations and navigation are visible. The sample PDF has one page and no selected printer, so Print is disabled. This capture does not establish how the enabled action looks. The edge editor is at rest. It needs a real drag test to verify magnification.

![iPhone light](ios-light.jpg)

### Android dark

The same hierarchy is visible with darker cards. The manager exposes USB and Bluetooth options. Settings uses a text value for accent colour. The fixture lacks the two additional printers in the design.

![Android dark](android-dark.jpg)

### iPhone dark

The native Settings sheet uses a Done button and grouped controls. The manager shows an empty saved list alongside the fixture, with queue and diagnostics below. The extra space below the tiles and smaller text remain visible differences.

![iPhone dark](ios-dark.jpg)

## Builds and checks

- [Android emulator job](https://github.com/mbaniya/Wifi-Printer/actions/runs/50822102824/job/156847017721) succeeded. [Android-preview](https://github.com/mbaniya/Wifi-Printer/actions/runs/50822102824/artifacts/17445394472) includes app-debug.apk and original PNGs. Extract and use adb install on a clean emulator. Do not replace a signed installation with this APK.
- [iPhone simulator job](https://github.com/mbaniya/Wifi-Printer/actions/runs/50821268480/job/156844157267) succeeded with 22 tests and zero failures. Its Android job failed. The later Android-only run above supersedes that result. [iPhone-preview](https://github.com/mbaniya/Wifi-Printer/actions/runs/50821268480/artifacts/17448675402) includes Simulator.zip. Unzip it and drag the .app onto a booted iPhone Simulator on a Mac. It cannot install on a physical iPhone.
- Local Java assertions passed in PrintAttemptTest, StandardRasterTest and OptionsTest. Coverage includes persistent uncertain outcomes, duplicate guards, test-copy limits, synthetic PCL and PostScript payloads and job options.
- Neither virtual device proves router discovery, camera capture, physical output, upgrade retention or scanner compatibility. See the [requirements and hardware checklist](../MOBILE-REVIEW.md).
