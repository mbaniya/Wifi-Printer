# WiFi Printer — Software Requirements Specification
Version 1.0 | 2026-12-17 | Approved product choices; technical baseline proposed

## Purpose and scope
Free, ad-free, open-source native Android and iOS/iPadOS toolkit for local printing, scanning and document processing. No account, cloud conversion or mandatory internet. Existing Android 8+ and iOS 17+ targets retained pending dependency checks. English initially. Users include home and small-office printer owners. Soft Pastel UI with system/light/dark modes, accessible text scaling and contrast.

## Functional requirements
| ID | Requirement | Acceptance |
|---|---|---|
| FR-01 | Discover local printers automatically; refresh and manual host/port/queue entry | Discover advertised printers, deduplicate, explain permission or discovery failures; manual fallback |
| FR-02 | Add, edit, delete, select default and manage profiles | Changes persist across restart; deletion confirms and removes credentials |
| FR-03 | IPP/IPPS, RAW and LPR; USB and Bluetooth where supported | Capability matrix per platform; unsupported transport clearly disabled |
| FR-04 | Select PDF or images from files, gallery or share sheet; preview pages | Preview matches selected page range, orientation, copies, scale and supported paper/colour options |
| FR-05 | Validate driver and encoded data before submission; send once | Unsupported or unknown format blocks printing until explicitly configured and validated; no automatic retry after ambiguous outcome |
| FR-06 | Track jobs and cancel when supported | Distinguish submitted, confirmed completed, failed, cancelled and unknown; report cancellation limits |
| FR-07 | Camera/gallery scanner with automatic quadrilateral detection, stable auto capture and manual fallback | Detect sample paper; allow four-corner adjustment, perspective correction, rotation and full-image fallback |
| FR-08 | Enhance scans and manage pages | Original, document, grayscale, B&W, brightness, contrast, shadow reduction; reorder/delete/add pages |
| FR-09 | Export scans as PDF/JPEG/PNG; optional searchable PDF | Save/share/print locally; OCR preserves page image and aligns text; report unsupported language |
| FR-10 | Image-to-PDF and PDF merge/split/reorder | Output page order matches preview; originals unchanged |
| FR-11 | Image compression including batch, quality, resize, format and optional target size | Show actual output bytes; target best effort; retain original; optional metadata removal |
| FR-12 | PDF compression presets and advanced image resolution | Preserve searchable text where possible; disclose quality loss; report actual output size |
| FR-13 | Local document library, export and history | Open, rename, delete, share and print saved documents; history distinguishes file actions and print outcomes |
| FR-14 | Settings and permissions | File tools work without printer/network permission; request camera only when needed; system/light/dark |
| FR-15 | Diagnostics | Redact credentials and document content; expose protocol, format and error status; user-controlled export |

## Nonfunctional requirements
- NFR-01 Privacy: no ads, analytics or document upload; local processing; no account. Explicit network permission for discovery.
- NFR-02 Security: OS secure credential storage; TLS verification; explicit consent for plaintext credentials on trusted LAN; never log secrets; reject unexpected redirects.
- NFR-03 Reliability: preserve originals; atomic exports; handle cancellation, storage exhaustion, malformed/encrypted files, interrupted jobs and app restarts. Never silently duplicate jobs.
- NFR-04 Performance: background processing, progress and cancellation for long operations; bounded memory and file/page limits; benchmark before setting numerical targets.
- NFR-05 Accessibility: scalable fonts, screen-reader labels, sufficient contrast, touch targets, no colour-only status.
- NFR-06 Maintainability: modular native apps, shared driver fixtures, CI, versioned docs, reproducible release instructions.
- NFR-07 Distribution: signed Android builds with stable key; iOS unsigned IPA for user signing until distribution route approved. Preserve app IDs.
- NFR-08 Compatibility: physical printer testing required; no universal compatibility claim.

## Constraints and release gates
Android currently works on user's Brother DCP-1510 via Nokia router; iOS reported continuous blank pages. Root cause unverified. Disable unsafe iOS test printing until driver/transport parity and bounded physical test pass. USB/Bluetooth iOS support is feasibility-dependent. OCR, compression libraries and licensing require review. Existing debug APK is a development preview. No public stable release until critical tests pass.
## Out of scope
Cloud sync, paid subscriptions, remote internet printing, guaranteed support for every printer, guaranteed compression target.
## Traceability
See SDD.md, activity-diagrams.md and test-plan.md. Changes to baseline require documented review.
