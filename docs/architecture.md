# Architecture — implementation map

Development review, PR #14. Refer to [original SDD](SDD.md) for design intent. The implementation is native; the app is not architecturally divided into fully independent repositories/use cases.

## System entry points

Android passes a spooled PDF to SavedPrinterService. The service checks the opted-in profile, acquires the same PrintAttempt gate as MainActivity, applies the selected driver through PrintEncoder, then submits using Transport. It never starts a second submission automatically. External VIEW and SEND intents open the main preview separately.

On iOS, PrintDesk receives shared data from ShareController inside the extension or a file URL from the system in the app. Both go through the same document checks. The two containers keep separate credentials.

Flatbed clients resolve local AirScan endpoints, start one job and retrieve one JPEG. The image returns to the app preview for saving or printing. See [security notes](SECURITY.md).

## Boundaries and data flow

- Android Java activities: MainActivity orchestrates print preview, profile management, job history and transport; ScanActivity, DocumentToolsActivity, PDFToolsActivity and BatchActivity are independent tool screens. UI uses native controls and pastel resources (including values-night). Document processing uses platforms' image/PDF rendering, PDFBox-Android text-preserving copies, and worker executors.
- iOS SwiftUI: PrintConf/PrintDesk, LivePrinterQueue, PrinterDiscovery, DocumentScanner (VisionKit), ScanLibraryView, PDFDesk, PDFCompressionView, BatchImageDesk, ConversionDesk and PastelTheme. LocalStore uses preferences and Keychain. ShareController loads attachments into a separate app extension context; it has separate saved printers and history.
- Shared driver: ios/Driver/PrintDriver.cpp, GrayRaster.h and brlaser sources, Android JNI adapter via mobile Brother class; separate platform PCL/PostScript and direct PDF rendering. Portable tests decode Brother, PWG and URF using independent decoder/CUPS. This establishes selected encoder behavior, not full mobile output parity.
- IPP: Android JobOptions, Transport, IppJobs; Swift Core/IPP.swift, IPPClient.swift, DriverCatalog, raster models. These encode and parse network protocol, while UI handles interpretation. Socket/direct adapters handle legacy RAW/LPR and Android USB/Bluetooth. No cloud-processing backend.
- Persistence: Android SharedPreferences for profiles/history, Secrets AES-GCM in Android Keystore with endpoint-bound AAD; iOS UserDefaults for profiles/history, device-only Keychain for passwords. Original user documents accessed through platform file picker/security-scoped URLs, not edited in place. Library intentionally saved separately; generated copies may use cache/private temp or explicit export URLs.

## Safety state and trust boundaries

```text
read-only input -> bounded decode/layout -> selected driver -> payload validation
 -> explicit confirmation / one copy for test sheet -> send once
 -> verified acknowledgement -> Accepted -> observed remote state
                                |           Processing/Completed/Cancelled
                                | no proof of delivery -> Unknown outcome
local preflight/rejection -> Failed; do not equate sent with printed
```

IPP operations have a per-request identity; reject malformed responses (QA-01). Queue IDs are meaningful only within a printer/queue and live snapshot; ambiguous IDs must not be cancellable (QA-04). Network error after sending is treated as uncertain and must not trigger automatic retry (QA-02). Raw/spool transport without remote completion tracking cannot be presented as confirmed printing. Print cancellation is distinct from completion; buffered pages may continue. See defect register for specific implemented changes and verification.

Public inputs (documents, discovered hostnames, remote printer bytes) cross trust boundaries and must be validated. Normal TLS policy is platform trust; explicit iOS pin is a user-verified exception, not global trust bypass. Unencrypted legacy protocols require session approval. Credentials do not belong in history.

## Build pipeline

Android Gradle / JDK 17 / SDK 35 / NDK + CMake builds API26+ package org.wifiprinter.mobile. iOS XcodeGen + Xcode builds com.mbaniya.PrintConf and com.mbaniya.PrintConf.Share (iOS 17+), plus portable Swift core. Actions build/test both; the debug APK is for isolated tests and the IPA is unsigned until signed for device. Check hashes and metadata, retain code revision and CI report, no automatic production release.

