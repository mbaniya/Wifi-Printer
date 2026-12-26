# WiFi Printer · virtual review · PR 14

[Before and after with approved designs](review-2/README.md) · [Virtual launch instructions](RELEASE.md) · [Known limitations](KNOWN-ISSUES.md)

The release channel is unchanged. Use isolated virtual devices only at this stage. The Android and iOS jobs below apply to different revisions. The later Android-only changes did not alter the iOS files. Run the full release checks on a common revision before signing.

| Platform | Revision | Evidence | Artifact |
|---|---|---|---|
| Android | [886e0e18](https://github.com/mbaniya/Wifi-Printer/commit/886e0e1875b1c65e4ec485b946411c9c7e2a4866) | [Job 160195977603](https://github.com/mbaniya/Wifi-Printer/actions/runs/51817332856/job/160195977603) | [Download preview](https://github.com/mbaniya/Wifi-Printer/actions/runs/51817332856/artifacts/17860273326) |
| iOS | [12504861](https://github.com/mbaniya/Wifi-Printer/commit/12504861a9b69a3dccfc33db68fe0647c5eba9e1) | [Job 160190766457](https://github.com/mbaniya/Wifi-Printer/actions/runs/51815706581/job/160190766457) | [Download preview](https://github.com/mbaniya/Wifi-Printer/actions/runs/51815706581/artifacts/17859789942) |

## What to inspect

Start with the empty Home screen, then inspect Office, Preview, Printers, Setup, Settings, History, Scanner and Crop. Check navigation in both themes. Confirm that a single-page document has no redundant page selector. Use sample data only. No physical installation or release is part of this review.

[Android system service](ANDROID-PRINT-SERVICE.md) · [iOS share sheet](IOS-INTEGRATION.md) · [AirScan](SCANNING.md) · [Setup](PRINTER-SETUP.md) · [Troubleshooting](TROUBLESHOOTING.md)

## Requirements

| Area | Status | Findings |
|---|---|---|
| Android and iOS virtual builds | Completed and verified | Separate successful jobs. See linked captures and logs. |
| Home layout | Completed and verified | Illustrated 2×2 layout in default light and dark captures. History and setup fields are off Home. |
| Preview, navigation and appearance | Partially implemented | Pinned print action, separate settings, appearance controls and Back handling. Preview density differs. Check persistence, landscape, screen readers, focus and return after import. |
| Printer management and queue | Partially implemented | Profile, test and queue controls available. Test edit, delete, retained profiles and status on real devices. |
| Print regression tests | Completed and verified | Java host checks include 107 extended IPP cases and 2,925 page-range combinations. See the test ledger for platform coverage. No physical outcome inferred. |
| Discovery and transport | Partially implemented | Manual HTTP IPP remains available. IPPS, RAW 9100 and LPR/LPD are selectable on Android. Validate advertised services, TLS failures and compatible printer languages separately. |
| Submission safety and privacy | Partially implemented | Duplicate and uncertain state guards covered by Java checks. Preserve explicit unencrypted consent. Check certificate failures, stored credentials and exposure of technical errors before shipping. |
| External printing | Partially implemented | Android PrintService, VIEW and SEND, iOS document opening and share extension implemented. Real source apps and signed devices remain unverified. |
| Phone scan | Implemented, awaiting physical verification | Android perspective crop and magnification. iOS VisionKit and photo edge adjustment. Check camera, page order, corner zoom, rotation and PDF/image export. |
| Network scan | Partially implemented | Single-page AirScan retrieval, preview and JPEG export implemented. Android synthetic HTTP cases passed. Real device negotiation and output unverified. |
| OCR removal | Completed and verified | Removed both OCR screen sources, Android entry, Tesseract dependency and model task. Package check recorded below. |
| Compression and merging | Deferred to a future phase | Excluded from Home. |
| Performance and accessibility | Partially implemented | Compact and larger text captures reviewed. No measured speed or memory improvement claimed. Stress-test large PDFs and repeat scans. |
| Signed upgrade and physical testing | Blocked by missing environment or credentials | No attached Brother, router or signed device upgrade test. Keep release on hold. |

## Revision checks

- Android 15 emulator passed three instrumentation cases. The package exposes a service guarded by BIND_PRINT_SERVICE, opens a one-page PDF via VIEW, and previews a JPEG via SEND. These checks exercise in-app handling. They do not prove a third-party app can complete a print job.
- The initial Android test fixture used a PDF object as an automatically closeable resource and failed to compile. Explicit cleanup fixed the fixture. The tests passed on the rerun. The short-screen capture then prompted a preview-height correction.
- Android host checks passed. Coverage includes 2,925 page-range combinations, 107 extended IPP checks, persistent uncertainty and duplicate protection, raster payloads and a local HTTP flatbed fixture. The fixture checks an initial busy response, a single job submission, origin pinning, a redirect, a malformed path and an invalid image marker. The iOS and Android scan request XML matched. There was no live scanner test.
- The iPhone job passed 22 Swift core tests and two UI tests. The UI tests covered scan-library return, printer and settings navigation, forward and back page changes and returning Home. Simulator.zip contains the share extension. Signed sharing from Files or Photos remains open.
- No physical printer, scanner, Wi-Fi router, camera, upgrade or signed release was exercised. The simulator captures use synthetic sample documents. The launch helpers are intended for an installed local SDK. This review ran the CI launch commands and syntax-checked the Mac helper, without running either desktop helper against a local SDK.
- Compared emulator debug APKs from runs 18 and 21. Package size fell from 41.9 MiB to 12.3 MiB after OCR removal. No Tesseract assets or OCRActivity class reference was present in the final APK. This comparison measures package size only.

## Brother DCP-1510 and Nokia G-0425G-B

1. Keep the working install intact. For upgrade checks use the same app identifier and signing key on a test device. Verify saved settings and profiles after an in-place upgrade.
2. On the same Wi-Fi check discovery first, then the known working manual IPP HTTP queue. Confirm consent. Test IPPS separately and avoid silent fallback.
3. Preview one marked A4 sheet at one copy. Confirm scale, rotation, margins and job status. Stop on blank output or an uncertain result. Check the queue before any retry.
4. Test Photos and Files handoff, cancellation, Back, page ranges and offline recovery separately. Check that normal screens hide technical logs.
5. Scan two pages with the phone, adjust corners and reopen the export. Check scanner advertisement independently. A print queue alone cannot establish scan support.

