# WiFi Printer — Project standards and roadmap
Version 1.0 | 2026-12-17
Display name: WiFi Printer. Existing repository URL mbaniya/Wifi-Printer retained. Android WiFi-Printer.apk; iOS WiFi-Printer-iOS-unsigned.ipa. Preserve existing bundle/application identifiers and internal target names unless migration approved. Remove PrintConf from user-facing labels and future downloadable artifacts. Semantic versioning; tags vMAJOR.MINOR.PATCH. Documentation titles use WiFi Printer; filenames use lowercase kebab-case except SRS.md and SDD.md.
## Roadmap
- v0.2.1: iOS safety and parity, discovery, naming and regression.
- v0.3.0: Soft Pastel UI and printer CRUD.
- v0.4.0: scanner and library.
- v0.5.0: image/PDF conversion and compression.
- v0.6.0: merge/split/reorder and OCR.
- v0.9.0: beta hardware/security/accessibility testing.
- v1.0.0: stable signed release.
## Change control
Use feature branches, reviewed pull requests, requirement IDs and test evidence; no replacement of working Android APK until regression passes. Update changelog and docs per release. Existing debug signing is not a permanent release identity.
