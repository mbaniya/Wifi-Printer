# Mobile review · draft 14

[Native screenshots, design comparisons, build downloads and installation](visual-review/README.md)

## Requirements

| Area | Status | Findings |
|---|---|---|
| Android and iOS virtual builds | Completed and verified | Separate successful jobs. See linked captures and logs. |
| Home layout | Completed and verified | Illustrated 2×2 layout in default light and dark captures. History and setup fields are off Home. |
| Preview, navigation and appearance | Partially implemented | Pinned print action, separate settings, appearance controls and Back handling. Preview density differs. Check persistence, landscape, screen readers, focus and return after import. |
| Printer management and queue | Partially implemented | Profile, test and queue controls available. Test edit, delete, retained profiles and status on real devices. |
| Print regression tests | Completed and verified | Three Java test programs and 22 iOS tests passed. No physical outcome inferred. |
| Discovery and transport | Partially implemented | Manual HTTP IPP remains available. IPPS, RAW 9100 and LPR/LPD are selectable on Android. Validate advertised services, TLS failures and compatible printer languages separately. |
| Submission safety and privacy | Partially implemented | Duplicate and uncertain state guards covered by Java checks. Preserve explicit unencrypted consent. Check certificate failures, stored credentials and exposure of technical errors before shipping. |
| External printing | Partially implemented | Android PrintService and iOS external file handoff remain open for end-to-end acceptance. |
| Phone scan | Implemented, awaiting physical verification | Android perspective crop and magnification. iOS VisionKit and photo edge adjustment. Check camera, page order, corner zoom, rotation and PDF/image export. |
| Network scan | Partially implemented | AirScan discovery only. Direct acquisition is outstanding. |
| OCR removal | Partially implemented | Removed from Home. Full dependency removal unverified. |
| Compression and merging | Deferred to a future phase | Excluded from Home. |
| Performance and accessibility | Partially implemented | Compact and larger text captures reviewed. No measured speed or memory improvement claimed. Stress-test large PDFs and repeat scans. |
| Signed upgrade and physical testing | Blocked by missing environment or credentials | No attached Brother, router or signed device upgrade test. Keep release on hold. |

## Brother DCP-1510 and Nokia G-0425G-B

1. Keep the working install intact. For upgrade checks use the same app identifier and signing key on a test device. Verify saved settings and profiles after an in-place upgrade.
2. On the same Wi-Fi check discovery first, then the known working manual IPP HTTP queue. Confirm consent. Test IPPS separately and avoid silent fallback.
3. Preview one marked A4 sheet at one copy. Confirm scale, rotation, margins and job status. Stop on blank output or an uncertain result. Check the queue before any retry.
4. Test Photos and Files handoff, cancellation, Back, page ranges and offline recovery separately. Check that normal screens hide technical logs.
5. Scan two pages with the phone, adjust corners and reopen the export. Check scanner advertisement independently. A print queue alone cannot establish scan support.
