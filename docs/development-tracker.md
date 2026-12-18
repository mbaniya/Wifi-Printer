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

## Integrated preview — 18 December 2026
Draft [PR #13](https://github.com/mbaniya/Wifi-Printer/pull/13), branch `development/integrated-preview`, head `3cbe4c8fd765370c3c5f12a5a063d9396d3e8a98`. All six workstreams now have first source changes. Earlier status rows are historical; superseded by this update.

| Workstream | Initial implementation | Remaining |
|---|---|---|
| 01 | iOS live Get-Jobs, explicit per-job Cancel-Job, grouped response parsing, safe test page and codec tests | Physical queue compatibility, secure negotiation, discovery/share, driver recommendation |
| 02 | Lavender tint and custom confirmation sheet | Full Soft Pastel layout, simplified profile CRUD, notifications |
| 03 | VisionKit scan + local PDF library with export/delete | Enhancement, richer library and formats |
| 04 | Image-to-PDF and JPEG quality/dimension controls | Batch, PDF compression, async processing and temp-file cleanup review |
| 05 | PDF merge/extraction/reorder | OCR and richer preview |
| 06 | PR build workflows enabled | CI verification, hardware regression, stable signing and release |

Android printing code unchanged; Android feature parity still required. iOS and Android preview workflows started: [iOS](https://github.com/mbaniya/Wifi-Printer/actions/runs/50298115930), [Android](https://github.com/mbaniya/Wifi-Printer/actions/runs/50298115988). No successful native build or test run claimed yet. No release or current install replaced. PR #12 is an earlier overlapping stability draft; review via integrated PR #13, not both merged independently.

## Second implementation pass — PR #13
Original integrated preview (3cbe4c8) passed both workflows: portable driver/raster and Swift tests, native iOS compilation and IPA packaging, Android options tests and APK/AAB compilation. No build errors were observed. No new physical printer or document-tool tests performed.

Further changes on `development/integrated-preview` through `fb656db7f61655d5ff377305733933e081728f4e`:
- Known Brother legacy models take precedence over advertised PDF on both platforms, with regression tests. Saved profiles are not automatically rewritten by this change.
- iOS saved-printer list, explicit add/edit/delete, advanced diagnostics, Settings tab, AirPrint fallback, and PDF compression with opt-in image-only mode. Rewrites are best effort; the original remains unchanged, output must be smaller, and searchable text loss in image-only mode is disclosed.
- Android four tabs, system-printing fallback in Settings, explicit print summary and single-sheet diagnostic jobs.
- iOS sharing requests concrete provider representations, tries a data fallback and shows errors. Discovery shows resolution failures, refresh and manual setup. These are candidate fixes, not device-verified resolutions.

Intermediate revision 044898c passed portable and Android jobs; native iOS queued at inspection. Latest revision CI: [iOS](https://github.com/mbaniya/Wifi-Printer/actions/runs/50299221254), [Android](https://github.com/mbaniya/Wifi-Printer/actions/runs/50299221412), pending at inspection. Keep PR #13 draft, preserve installed apps and public APK. Remaining: full native testing, printer queue on Android and device verification on iOS, secure IPPS capability check, Android document-tool parity, batch tools, OCR, scanner enhancements, storage/cleanup review and release gates.

## Third implementation pass — general compatibility
Previous revised builds (fb656db) passed iOS native packaging, portable tests and Android compilation. New preview adds Android local image compression/PDF conversion and standard IPP queue/cancel with grouped-parser tests, iOS offline OCR text export (not searchable PDF), stricter model-token recognition and cross-brand recommendation tests. General compatibility matrix is in the preview branch at docs/general-compatibility.md. Brother/Nokia is a single user-tested configuration, not a global preset. New changes need CI and physical review. Android PDF compression/merge/reorder, searchable PDF OCR, full scanner enhancement, secure IPPS and broader physical compatibility remain open.

## Fourth implementation pass — PDF tools, scanner and searchable OCR
- Android: new private PDF tools activity with native PdfRenderer and bounded JPEG PDF writer; page selection/order/removal, merge/extract and image-only compression. Source stays unchanged; output page count is validated, compression only succeeds when smaller. Structural writer tests added to CI. Text-preserving Android editing remains outstanding.
- Android: enhanced scanner activity uses camera/gallery, bright-paper corner heuristic with manual four-corner review, perspective transform, grayscale/B&W, multi-page PDF or last-page JPEG export. Live auto-capture, robust segmentation, library persistence and scanner lifecycle tests remain outstanding.
- iOS: searchable PDF candidate using Vision and invisible Core Text positioned text, checks page count and extractable text. It is a new visual raster copy, not preservation of vector content/links/forms. Actual text alignment and visibility require device testing. Android OCR still outstanding.
- Both platforms: discovery suggestions require explicit selection, credential-free read-only IPPS probe without TLS bypass or profile mutation. Compatibility specification and T24–32 acceptance gates expanded on preview branch.
- Build evidence: previous 92914d9 portable and Android passed; native iOS in progress. Revision 562dea6 Android and portable Swift passed; native iOS queued. Revision 4b6d1ad Android and portable Swift passed; native iOS running at inspection. See [Android](https://github.com/mbaniya/Wifi-Printer/actions/runs/50301812383), [iOS](https://github.com/mbaniya/Wifi-Printer/actions/runs/50301812372). No observed failures in inspected runs. Later documentation-only head b049008 does not change app code. No physical tests or release replacements. No new external PDF or OCR dependency added this pass; open-source Android OCR and maintained text-preserving PDF dependency need security/licensing review.

## Fifth and sixth passes — beta preparation
Fifth pass: Android English offline OCR with bundled checksum-verified model, text-preserving PDF page assembly, scan library and review; both platforms received compact pastel navigation and tool cards, iOS scan filters/preview. PDF and OCR dependency review required. Android release dependency collection failed with Java heap space; increased Gradle heap/limited workers; subsequent runs 50303708118, 50303853838 and 50304007277 passed. Earlier native iOS run 50303099549 passed.

Sixth pass: both platforms now have bounded batch image compression and multi-image PDF creation, and best-effort batch text-preserving PDF rewrite with smaller-only exports. Android exports ZIP or PDF; iOS multi-file share with editable image order. Added Android emulator device-regression workflow and image resize/batch PDF test. Superseded PR builds are canceled by concurrency policy. Prior Android code revisions passed compilation and portable tests; emulator execution pending at inspection. Candidate version 0.9.0 build 6 (Android beta.1 versionCode 6); preserve IDs; package verification and SHA-256 enabled. Latest code-bearing revision cfbcce9 CI [iOS](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305334888), [Android](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305334882). Release readiness checklist on preview branch. No verified beta or public release yet: exact candidate CI, device tests, physical print tests, dependency/license/security review and signing remain gates. Existing installed builds and public APK unchanged.

Final inspection: Android emulator job 155167785127 in run 50304831682 completed successfully; log shows 3 tests started and finished on API 35 emulator and BUILD SUCCESSFUL. That is runtime evidence for earlier revision dde0617, not the final candidate. Superseding docs-only head 22def49 triggered candidate CI [iOS](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305552232), [Android](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305552297). Exact final candidate remains pending; earlier cfbcce9 runs were superseded. No release published.
