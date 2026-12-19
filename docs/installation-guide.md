# Installation and upgrade guide — test candidates only

The public v0.2 build 5 APK and existing installations remain unchanged. This document is not release authorization. Build 6 is a gated development candidate; obtain only the artifact from the successful PR #13 run associated with the approved test revision. See [test-results](test-results.md), [release-readiness](release-readiness.md), and [physical safety prerequisites](physical-device-testing.md). No live printing until safety gates pass.

## Android (8 / API 26+)

1. On a spare device, note privately any existing printer settings; keep the current working installation. Compare tested artifact's revision, version 0.9.0-beta.1 / code 6 and identity org.wifiprinter.mobile.
2. Download development artifact from [Android Actions](https://github.com/mbaniya/Wifi-Printer/actions/workflows/android.yml) after required approval. Extract the archive containing APK and SHA256SUMS.txt, then verify via `sha256sum -c SHA256SUMS.txt` or equivalent and Android SDK `apksigner verify --verbose --print-certs <apk>`. Compare signer to installed app. A debug signature is not production signing.
3. Install with Android's consent for the chosen trusted file-manager/browser (revoke after testing). If update fails due to signing mismatch, stop, do not uninstall existing working build. Unsigned release APK and AAB are not equivalent installable artifacts.
4. Check version in History/About and exercise file tools offline before any printing. Document profile persistence and verify no unintended submission.

## iOS (17+)

1. Obtain approved candidate from [iOS Actions](https://github.com/mbaniya/Wifi-Printer/actions/workflows/ios.yml), confirm bundle com.mbaniya.PrintConf and Share bundle com.mbaniya.PrintConf.Share, 0.9.0 build 6. Verify the distributed file against workflow SHA-256 checksum. The IPA is unsigned, not an App Store install.
2. See [distribution.md](distribution.md) for personal signing/AltStore guidance. Use same signing identity and Apple ID as existing installation only if verified compatible; otherwise use a spare test device. Do not remove existing working app. Share extension requires appropriate provisioning and has separate saved settings.
3. Verify version/extension, profile/history retention, File/Open and Share only on test documents. Approve LAN access only for printer testing; camera only when requested.

## Build and recovery

Source build commands and prerequisites in [README](../README.md). Use verified commit and platform workflows rather than unrelated successful artifacts. Secure signing key and credentials outside source. Retain previous packages and signed upgrade evidence. A downgrade may be prohibited by OS or signing differences; no guaranteed data rollback, so preserve working installation and confirm a deliberate recovery path on spare hardware. No public APK replacement, release tag, store listing or distribution until explicit approval.
