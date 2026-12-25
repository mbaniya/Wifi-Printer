<div align="center">
  <img src="docs/logo.svg" width="84" height="84" alt="WiFi Printer logo">
  <h1>WiFi Printer</h1>
  <p><strong>Print PDFs, photos and camera scans from iPhone, iPad and Android.</strong></p>
  <p>
    <a href="https://mbaniya.github.io/Wifi-Printer/">Website</a> ·
    <a href="https://github.com/mbaniya/Wifi-Printer/releases/download/v0.9.0-beta.1/WiFi-Printer.apk"><strong>Download Android APK · v0.9.0 Beta 1</strong></a> ·
    <a href="#iphone-and-ipad">iPhone and iPad</a> ·
    <a href="docs/compatibility.md">Compatibility</a> ·
    <a href="PRIVACY.md">Privacy</a>
  </p>
</div>

WiFi Printer is a free, open-source app for network printers and USB printers shared by compatible routers. It started with a practical problem. A USB laser printer worked from a computer, but phones couldn't find the router's print queue. WiFi Printer lets you discover advertised printers, ask a print server for its queues, or enter a queue manually.

The app renders documents on your phone and sends them to the selected printer. It has no app account, ads or cloud conversion service. You can save printer profiles, preview pages, choose a page range, adjust scale and rotation, and review recent jobs.

**[v0.9.0 Beta 1 · Build 6](https://github.com/mbaniya/Wifi-Printer/releases/tag/v0.9.0-beta.1)** is available under **Releases → Assets**. Physical printing safety checks are pending. Use offline document tools for now.

## Development preview · PR 14

For the redesigned app use the [virtual review builds](docs/MOBILE-REVIEW.md) and [launch instructions](docs/RELEASE.md). The release links below point to the older published version. Use a clean emulator or simulator for this review.

[Android system printing](docs/ANDROID-PRINT-SERVICE.md) · [iOS sharing](docs/IOS-INTEGRATION.md) · [Scanning](docs/SCANNING.md) · [Known issues](docs/KNOWN-ISSUES.md)

## Android APK

**[Download WiFi-Printer.apk](https://github.com/mbaniya/Wifi-Printer/releases/download/v0.9.0-beta.1/WiFi-Printer.apk)** · Android 8 or later · 42.28 MB · Release signed

Open **WiFi-Printer.apk** in Downloads. No GitHub account or ZIP extraction is needed. Earlier previews used a different signing key. If Android rejects the update, keep the existing app installed to preserve saved printers and history.

<details>
<summary>Verify the signed APK</summary>

[Build workflow](https://github.com/mbaniya/Wifi-Printer/actions/runs/50496598243) · [Source code](https://github.com/mbaniya/Wifi-Printer/tree/v0.9.0-beta.1)

SHA-256

```text
c3182a6cf317418416b6ca0cdec797dba31ca7f5f47a7432c306223ffa9640f0
```

</details>

## iPhone and iPad

On iOS 17 or later, [download WiFi-Printer-unsigned.ipa](https://github.com/mbaniya/Wifi-Printer/releases/download/v0.9.0-beta.1/WiFi-Printer-unsigned.ipa). Personal signing is required. See the [installation and update guide](docs/distribution.md) for AltStore Classic and the optional Share extension.

## Connect a printer

| If you have… | Start here |
| --- | --- |
| A network printer | Join the same network, open **Printers** and run discovery. Prefer IPPS when available. |
| A printer connected to a router by USB | Enter the router address and IPP port, then tap **Find shared CUPS queues**. If the router hides its queue list, enter the exact path from a working computer or the router settings. |
| A Wi-Fi Direct printer | Join the printer's Wi-Fi network first, then discover it or enter its local address. |
| A printer with a known IP address | Choose IPP, IPPS, RAW or LPR and enter the port and queue required by the printer. |

Choose a print language the printer accepts. For example, a router may accept an IPP connection while the attached USB printer still requires Brother raster data. A successful submission only confirms that the job was sent or accepted. Check the printer before retrying.

Plain IPP, RAW and LPR are unencrypted. Use them only on trusted networks. Use a dedicated printer password and save it on the device only if needed.

## Testing and contributions

An earlier iOS version printed through a Nokia router to a Brother DCP-1510. The [compatibility matrix](docs/compatibility.md) lists tested formats, experimental features and limitations. To [report a test or a problem](https://github.com/mbaniya/Wifi-Printer/issues/new), include the model, mobile OS, app version, connection, driver and what came out on paper. Keep passwords, network addresses and private documents out of public reports.

### Build from source

Run these commands from the repository root with the relevant platform tools installed.

```sh
# Brother encoder round trip and Swift tests
bash tests/test-driver.sh
swift test --package-path ios

# Grayscale encoder round trip on Linux with libcups.so.2
python3 tests/test-gray.py

# iOS on macOS with Xcode and XcodeGen
python3 scripts/generate-icon.py
(cd ios && xcodegen generate)

# Android with JDK 17, SDK 35, NDK, CMake and Gradle 8.10.2
gradle -p android :app:assembleDebug
```

The [iOS workflow](.github/workflows/ios.yml) and [Android workflow](.github/workflows/android.yml) contain the full build steps.

## Licence

[GPL-2.0-or-later](LICENSE). The shared Brother encoder in `ios/Driver/brlaser`, the decoder in `tests/brdecode.cc` and `docs/brlaser.drv.in` derive from [Peter De Wachter’s brlaser](https://github.com/pdewacht/brlaser/tree/2a49e3287c70c254e7e3ac9dabe9d6a07218c3fa). WiFi Printer is an independent project.

