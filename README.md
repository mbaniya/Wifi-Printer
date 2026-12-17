<div align="center">
  <img src="docs/logo.svg" width="84" height="84" alt="WiFi Printer logo">
  <h1>WiFi Printer</h1>
  <p><strong>Print PDFs, photos and camera scans from iPhone, iPad and Android.</strong></p>
  <p>
    <a href="https://mbaniya.github.io/Wifi-Printer/">Website</a> ·
    <a href="#android-apk">Android APK</a> ·
    <a href="#iphone-and-ipad">iPhone and iPad</a> ·
    <a href="docs/compatibility.md">Compatibility</a> ·
    <a href="PRIVACY.md">Privacy</a>
  </p>
</div>

WiFi Printer is a free, open-source app for network printers and USB printers shared by compatible routers. It started with a practical problem. A USB laser printer worked from a computer, but phones couldn't find the router's print queue. WiFi Printer lets you discover advertised printers, ask a print server for its queues, or enter a queue manually.

The app renders documents on your phone and sends them to the selected printer. It has no app account, ads or cloud conversion service. You can save printer profiles, preview pages, choose a page range, adjust scale and rotation, and review recent jobs.

**v0.2 is a development preview.** Both mobile builds passed automated checks. Physical compatibility varies by printer, router and driver. Try one test page first.

## Android APK

**[Open Android build 5 on GitHub](https://github.com/mbaniya/Wifi-Printer/actions/runs/50032343758)** · [Browse all Android builds](https://github.com/mbaniya/Wifi-Printer/actions/workflows/android.yml)

Android 8 or later is required. GitHub requires sign-in to download Actions artifacts.

1. Open the build page in a browser and scroll down to **Artifacts**.
2. Select **WiFi-Printer-Android-development**. GitHub downloads a ZIP.
3. Extract the ZIP in Files, tap **app-debug.apk** and follow Android's installation prompts.

The separate **WiFi-Printer-Android-unsigned-release** archive is for developers. Its unsigned files cannot be installed directly. Development signing keys can change between builds, which may prevent an in-place update. Save your printer settings before removing an older installation.

If a download has expired, go to **Actions → Build WiFi Printer Android** and select the most recent successful run. [GitHub's artifact download guide](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts) explains where to find the files.

## iPhone and iPad

On iOS 17 or later, open the [iOS builds](https://github.com/mbaniya/Wifi-Printer/actions/workflows/ios.yml), choose a successful run and extract the **PrintConf-unsigned** artifact. The IPA requires signing. See the [installation and update guide](docs/distribution.md) for AltStore Classic and the optional Share extension.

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
