# WiFi Printer 0.9.0 beta candidate 1
Prepared 18 December 2026. Status: candidate, not verified release.

## Version and distribution
- iOS 0.9.0 build 6, bundle com.mbaniya.PrintConf and Share extension unchanged. IPA remains unsigned, requires personal signing. CI checks both Info.plist files, executables and produces SHA-256.
- Android 0.9.0-beta.1 versionCode 6, package org.wifiprinter.mobile unchanged. CI verifies debug APK signature and metadata and generates SHA-256. Debug signing is for isolated testing; it may not match the previous APK. Do not uninstall the existing working installation merely to try the candidate; use a spare device or backup and a deliberate migration.
- Android unsigned release APK and AAB are build outputs, not installable verified releases. Stable signing key and signing secrets must be confirmed before publishing. No public APK, Pages download, tag or release is replaced by this preview.

## Release gates
| Gate | Evidence / status |
|---|---|
| Prior baseline CI | Android packaging OOM resolved; subsequent Android CI passed. Previous native iOS and portable tests passed. |
| Candidate code CI | Exact code-bearing commit cfbcce90856162e715b2bfe07bc5ff82cf735c99, [iOS](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305334888), [Android](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305334882), pending at preparation. |
| Device regression | Android emulator workflow now invokes connectedDebugAndroidTest; require actual pass and report. Covers OCR, page-copy text/order, JPEG resize and generated batch PDF. Earlier in-flight emulator tests not a pass. |
| iOS runtime | Require scanner, PDF, OCR, batch, share, discovery and print tests on iPhone; native build alone does not validate runtime. |
| Batch processing | Images: 1–10, 32 MB combined input, 48 MB output, JPEG exports or combined PDF; iOS reorder, Android selection order. PDFs: best-effort rewrite, separate smaller-only results, per-file failure/skip summary, text/page-count checks. Verify file appearance, original integrity and cancellation. |
| Printer coverage | General capability-driven support, no universal or brand-wide claims. Test known Brother/Nokia fixture and representative IPP/PCL5/PostScript/driverless/raw setups; verified TLS and explicit legacy consent; confirm cancellation limitations. |
| Security and licenses | Review Android PDFBox/Tesseract dependencies, native ABI/page sizes, malformed input limits, GPL/Apache compatibility and notices, scratch-file lifecycle. Do not publish before review. |
| Accessibility and visual quality | Actual light/dark UI, large fonts, screen reader and touch-target review on both platforms. |
| Signing and release | Candidate artifact hashes, package IDs, upgrade compatibility, persistent key, physical acceptance and explicit approval before creating prerelease. |

The GitHub Actions build workflow is the candidate artifact source. The existing manual release workflow is not invoked. This document is a gate checklist, not a release authorization or proof of test results.
