# Mobile review · draft 14

Baseline 0.9.0 beta 1 build 6. Version unchanged. Do not distribute.

| Requirement | Status | Evidence or remaining check |
|---|---|---|
| Java payload regression | Completed and verified | StandardRasterTest passed locally with assertions enabled on Java 21. Synthetic PCL and PostScript only. |
| Print attempt regression | Completed and verified | PrintAttemptTest passed locally with assertions enabled. Covers duplicate guard, persistence failures, unknown outcomes and test copy cap. |
| Home and preview | Partially implemented | Home mixed jobs and tools with input controls. Separate document, photo and scan actions now lead into the existing flows. Compare against [concepts](wireframes/home-concepts.svg) after launch. |
| Navigation and appearance | Partially implemented | Check Android Back after import and iOS Scan after tab changes. Check iOS theme and larger text across restarts. Android appearance controls remain open. |
| Native screenshots and build artifacts | Blocked by missing environment or credentials | Linux workspace lacks Android SDK, KVM and Xcode. GitHub returned no runs for the app commits. Workflow YAML parsed and capture script passed bash -n. |
| OCR removal | Partially implemented | Home entries removed. Dependencies and secondary flows still need review. |
| Compression and merging | Deferred to a future phase | Home entries removed. |
| Discovery, TLS, native integration, PDF dimensions, scanning, accessibility, security and release | Partially implemented | Existing code remains unverified. No physical or native coverage claimed. |

## Virtual review

On a branch push inspect Mobile visual review in Actions. Android-preview should contain the debug APK and screenshots. iPhone-preview should contain Simulator.zip and screenshots. Use isolated devices and synthetic files only. Never install this debug APK over a signed release holding saved profiles.

The script currently targets launch screens only. Inspect light, dark and enlarged text captures for permission overlays and clipping. Repeat on small, standard and large devices, portrait and landscape. Capture printer setup, discovery, editing, file selection, single and multipage previews, photo controls, jobs, scan, corners, export, settings, diagnostics and recovery before approval.

## Physical hold

After native tests pass, check the existing saved HTTP queue and explicit consent on the same Wi-Fi. Check discovery separately. Use a single marked A4 sheet, one copy, and verify margins, orientation and queue state. Stop on blank output or unknown outcome and inspect the queue before any further submission. Check sharing from Files and Photos separately. Verify scanner exposure independently of printing.
