# WiFi Printer

Free, open-source local-network printing for iOS and Android. No app account, ads, subscriptions or cloud document conversion. This is the development milestone for v0.2, not a fully verified production release.

[Website files](docs/index.html) · [iOS CI](https://github.com/mbaniya/Print-conf/actions/workflows/ios.yml) · [Android CI](https://github.com/mbaniya/Print-conf/actions/workflows/android.yml) · [Compatibility](docs/compatibility.md) · [Privacy](PRIVACY.md)

## Install development builds
- **iOS 17+:** download the unsigned IPA from a successful iOS Actions build. Use AltStore Classic or your own Apple signing. Existing bundle identifier is retained to facilitate updates. Free personal signing requires periodic renewal.
- **Android 8+:** download a debug-signed APK from a successful Android Actions build. Test only; debug keys may change between builds. Stable releases require a persistent release signing key held outside GitHub source. Release APK/AAB CI outputs without that key are unsigned.
- GitHub Pages can serve the `docs/` folder on the default branch. The repository owner must enable Pages in repository settings (or configure GitHub Actions deployment). See [distribution](docs/distribution.md).

## Printer setup
Discover advertised printers or enter a local IP/hostname, port, protocol and queue manually. Query a CUPS server for shared queues when exposed. Choose an explicitly supported printer language. Try IPPS first. For plain IPP/RAW/LPD, explicit consent is required; traffic is not encrypted. Use a unique printer-only password. IPP query success or a sent job does not prove physical printing. If the result is uncertain, check the printer before retrying.

The initial physically verified setup was a Brother DCP-1510 connected to a router's USB print server. The project is not limited to that hardware. See the compatibility matrix for actual implementation and testing status.

## Build and test
```sh
bash tests/test-driver.sh
swift test --package-path ios
python3 scripts/generate-icon.py
cd ios && xcodegen generate
# Android: JDK 17, Android SDK 35, Gradle 8.10.2, NDK/CMake
# gradle -p android :app:assembleDebug
```

## Licence
GPL-2.0-or-later. The encoder under ios/Driver/brlaser, tests/brdecode.cc and docs/brlaser.drv.in derives from [Peter De Wachter’s brlaser](https://github.com/pdewacht/brlaser/tree/2a49e3287c70c254e7e3ac9dabe9d6a07218c3fa). Both apps reuse it. Store distribution requires review of GPL compatibility and store rules. See LICENSE. Contributions welcome; do not upload printer credentials, personal documents or signing keys.
