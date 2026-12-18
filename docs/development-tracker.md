# WiFi Printer — parallel development tracker
Updated 2026-12-18

Six agent-ready workstreams, not six running autonomous agents. Branches are created; no person or bot is assigned. Status is evidence-based and not an estimate of code completion.

## User-confirmed baseline
Second iOS installation, Brother raster + application/octet-stream, IPP HTTP, explicit legacy consent: test page, photo, one-page PDF, two-page PDF, selected page, two document copies, scaling, rotation, history/status, and saved settings after reopen reported working (10/12). Share menu and discovery not confirmed working. Prior runaway root cause unconfirmed. No credentials or private network identifiers published. Android working baseline remains unchanged.

## Workstreams
| ID | Scope | Branch | Issues | Current status |
|---|---|---|---|---|
| 01 | Stability and security | `development/v0.2.1-print-safety` | [#1](https://github.com/mbaniya/Wifi-Printer/issues/1), [#2](https://github.com/mbaniya/Wifi-Printer/issues/2), [#3](https://github.com/mbaniya/Wifi-Printer/issues/3) | Draft PR #12; user baseline 10/12; code and codec tests committed; CI evidence pending |
| 02 | Frontend and printer management | `development/v0.3.0-ui` | [#4](https://github.com/mbaniya/Wifi-Printer/issues/4), [#5](https://github.com/mbaniya/Wifi-Printer/issues/5) | Branch ready; SRS and wireframes available; implementation not started |
| 03 | Scanner and library | `development/v0.4.0-scanner` | [#6](https://github.com/mbaniya/Wifi-Printer/issues/6) | Branch ready; implementation not started |
| 04 | Conversion and compression | `development/v0.5.0-conversion` | [#7](https://github.com/mbaniya/Wifi-Printer/issues/7), [#8](https://github.com/mbaniya/Wifi-Printer/issues/8) | Branch ready; implementation not started |
| 05 | Advanced PDF and OCR | `development/v0.6.0-pdf-ocr` | [#9](https://github.com/mbaniya/Wifi-Printer/issues/9) | Branch ready; implementation not started |
| 06 | Quality and release | `development/v1.0.0-release` | [#10](https://github.com/mbaniya/Wifi-Printer/issues/10), [#11](https://github.com/mbaniya/Wifi-Printer/issues/11) | Branch ready; implementation not started |

## Task briefs and completion gates
### 01 — Stability and security
Scope: Implement live IPP Get-Jobs and Cancel-Job, secure negotiation, driver recommendations, discovery, naming; preserve saved MIME and credentials; address iOS share extension.

Acceptance: Mock queue/cancel and authentication tests; no duplicate submission; staged hardware regression; verify share and discovery; no silent plaintext downgrade.

### 02 — Frontend and printer management
Scope: Soft Pastel, compact typography, Home/Printers/History/Settings, printer CRUD, separate add/edit, explicit print confirmation, banners, advanced fallback.

Acceptance: CRUD persists and removes credentials; accessible light/dark layouts; confirmation only after deliberate action; integrate existing print coordinator without changing transport.

### 03 — Scanner and library
Scope: Camera/gallery, automatic paper edge detection, four-corner adjustment, perspective correction, filters, multi-page, PDF/JPEG/PNG and local library.

Acceptance: Offline operation; manual fallback; preserve originals; order correct; file lifecycle and permission tests.

### 04 — Conversion and compression
Scope: Image-to-PDF, image resize/quality/batch compression and PDF compression with actual byte counts; evaluate dependencies and licensing.

Acceptance: Output opens and renders; original unchanged; searchable text preserved where feasible; cancellation cleans temporary files; no cloud.

### 05 — Advanced PDF and OCR
Scope: Merge/split/reorder, page thumbnails, optional offline OCR with text layer, language feasibility.

Acceptance: Page count/order exact; text layer aligned; original retained; offline and licensing review; depend on library/conversion interfaces.

### 06 — Quality and release
Scope: v0.9.0 beta gates, build metadata, security/accessibility/device matrix, reproducible signing and final v1.0 release.

Acceptance: All critical gates pass; stable identities; both platform CI success; physical tests documented; release only after review; never replace stable binaries prematurely.

## Integration and progress rules
- Develop in isolated branches, use existing issue IDs and small commits. Rebase/merge updated main before integration; coordinate UI/domain interfaces and avoid overlapping edits. Workstreams 3–5 may prototype in parallel, but integration follows scanner/library then conversion then advanced PDF. Release gates depend on all workstreams.
- Use draft pull requests, CI, independent review and physical hardware evidence. Do not merge failing or unverified critical code. Never publish private credentials or user screenshots.
- Report branch, commit/PR, tests passed/failed/not run, blockers and next action; do not count branch creation as implementation progress.
- Existing [draft PR #12](https://github.com/mbaniya/Wifi-Printer/pull/12) is the first implementation change. Existing Android APK and installed iOS build remain untouched.
