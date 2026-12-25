# Virtual build verification · draft 14

[Build records and artifacts](MOBILE-REVIEW.md) · [Native comparison](review-2/README.md)

- Android 15 emulator passed three instrumentation cases. The package exposes a service guarded by BIND_PRINT_SERVICE, opens a one-page PDF via VIEW, and previews a JPEG via SEND. These checks exercise in-app handling. They do not prove a third-party app can complete a print job.
- The initial Android test fixture used a PDF object as an automatically closeable resource and failed to compile. Explicit cleanup fixed the fixture. The tests passed on the rerun. The short-screen capture then prompted a preview-height correction.
- Android host checks passed. Coverage includes 2,925 page-range combinations, 107 extended IPP checks, persistent uncertainty and duplicate protection, raster payloads and a local HTTP flatbed fixture. The fixture checks an initial busy response, a single job submission, origin pinning, a redirect, a malformed path and an invalid image marker. The iOS and Android scan request XML matched. There was no live scanner test.
- The iPhone job passed 22 Swift core tests and two UI tests. The UI tests covered scan-library return, printer and settings navigation, forward and back page changes and returning Home. Simulator.zip contains the share extension. Signed sharing from Files or Photos remains open.
- No physical printer, scanner, Wi-Fi router, camera, upgrade or signed release was exercised. The simulator captures use synthetic sample documents. The launch helpers are intended for an installed local SDK. This review ran the CI launch commands and syntax-checked the Mac helper, without running either desktop helper against a local SDK.
- Compared emulator debug APKs from runs 18 and 21. Package size fell from 41.9 MiB to 12.3 MiB after OCR removal. No Tesseract assets or OCRActivity class reference was present in the final APK. This comparison measures package size only.


## Earlier evidence

# Verification ledger — 19 December 2026

Release decision **Hold**. This record captures local execution and CI through bf40c71. Use the [PR checks](https://github.com/mbaniya/Wifi-Printer/pull/13/checks) for subsequent revisions. Do not combine jobs from different SHAs for acceptance.

## Interim native evidence

- [iOS bf40c71](https://github.com/mbaniya/Wifi-Printer/actions/runs/50368235869/job/155387974388) passed native packaging and Simulator compilation. The next revision adds a launch smoke test.
- [Android bf40c71](https://github.com/mbaniya/Wifi-Printer/actions/runs/50368235751/job/155388018511) ran six tests on API 35. Five passed, including the simulated receiver disconnect. One failed because the rotated fixture extracted as T H IR D P A G E. The revised test verifies the actual page geometry and rotation before reading text in the original unrotated coordinates of an in-memory copy. Exact normalized text, blank rotated output and incorrect spacing controls are required. The original files remain untouched.

## Reproducible checks

| ID | Expected | Actual | Environment | Status | Evidence |
|---|---|---|---|---|---|
| IPP-B | 33/33 | 24 passed, 9 incorrect successes | Linux JDK 21, assessed 22def49 | Failed | [Baseline](qa/baseline.txt) |
| IPP-R | All nine regressions fixed, all controls retained | 33/33 | Linux JDK 21, updated Transport | Passed | [Archive retest](qa/archive-retest.txt) |
| IPP-X | Exact outcome, no extra submission | 107/107 | Linux Java HTTP mock | Passed | [Per-case ledger](qa/communication.csv) |
| RANGE | All selections correct | 2,925/2,925 | Java host | Passed | [Output](qa/host-transport.txt) |
| PDF-J | Dimensions, order and sample colours match | Two rendered pages match | PyMuPDF host | Passed | [Output](qa/archive-retest.txt) |
| STATE | Block concurrent/uncertain transfer and cap test copies | Gate, restart marker and failure tests passed | Java host | Passed | [Log](qa/host-transport.txt) |
| RASTER | Reject damaged streams and round-trip valid pages | Brother decoded, CUPS PWG/URF matched, framing controls passed | Linux C++/CUPS | Passed | [CI](https://github.com/mbaniya/Wifi-Printer/actions/runs/50368235869/job/155387973849) |
| PCL-PS | Same bytes from common fixture, malformed jobs rejected | Java and Swift suites passed | Linux JDK and Swift | Passed | [Android host steps](https://github.com/mbaniya/Wifi-Printer/actions/runs/50368235751/job/155388019213) and [Swift](https://github.com/mbaniya/Wifi-Printer/actions/runs/50368235869/job/155387973849) |
| SWIFT | All core tests pass | 20 passed, 0 failures, baseline 13 | Linux bf40c71 | Passed | [Job](https://github.com/mbaniya/Wifi-Printer/actions/runs/50368235869/job/155387973849) |
| BUILD-A | Package Android and run instruments | Baseline packaged, 3 emulator tests passed | API 35, 22def49 | Passed | [Run](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305552297) |
| LINT | Zero errors | 12 errors and 83 warnings, fixes in next revision | Android 20f1d62 | Failed | [Run](https://github.com/mbaniya/Wifi-Printer/actions/runs/50367612871/job/155385780287) |
| BUILD-B | Build and lint after fixes | Invalid NDK ZIP stopped configuration | Android bf40c71 | Blocked | [Run](https://github.com/mbaniya/Wifi-Printer/actions/runs/50368235751/job/155388019213) |
| IOS-B | Native package checked | Job cancelled before runner assignment | macOS 26, 22def49 | Blocked | [Run](https://github.com/mbaniya/Wifi-Printer/actions/runs/50305552232/job/155170404978) |

Run `bash tests/test-ipp.sh --render-pdf` with JDK 17+ and PyMuPDF. Run `bash tests/test-driver.sh`, `bash tests/test-payload.sh`, `python3 tests/test-gray.py`, `bash tests/test-standard-raster.sh` and `python3 tests/test-android-native.py` from the repository root. The original Java mock and Base64 shim are unchanged. Input ZIP SHA-256 is 2003da1963841332d0f2ddbd2de5c5004df128fe9e4a2c83457d744e536a7727.

## Composite acceptance

H = host Java/C++ or Python logs above. S = Swift/Linux job above. A = baseline Android emulator. D = native device, network or physical evidence still needed. See [procedures](test-plan.md), [defects](defect-register.md), [performance](performance-report.md) and [security](security-review.md).

| ID | Expected | Actual | Environment and evidence | Status |
|---|---|---|---|---|
| T01 | One profile candidate; useful fallback | No execution evidence on this candidate. | D | Not Tested |
| T02 | Persist correct state; secret removed | No execution evidence on this candidate. | D | Not Tested |
| T03 | Correct capability; unsupported disabled | Shared driver round trips passed. Endpoint and direct transport trials outstanding. | H, D | Partially Verified |
| T04 | Preview and encoded page count match | 2,925 host ranges passed. Preview and actual print counts remain open. | H, D | Partially Verified |
| T05 | Equivalent valid printer data and correct job framing | Brother/PWG/URF and common PCL/PS fixture passed. Full mobile capture remains open. | H, S, D | Partially Verified |
| T06 | Block submission | Malformed framing and page counts rejected in offline checks. End-to-end mismatch trials remain open. | H, D | Partially Verified |
| T07 | Unknown status; exactly one submission | Mock timeout returned unknown with one submission. Persistence guard host tests passed. Native verification required. | H, D | Partially Verified |
| T08 | Accurate status; no promise for buffered pages | All 11 original Cancel-Job cases passed. Live permission and buffering checks outstanding. | H, D | Partially Verified |
| T09 | Exactly one correct page; no runaway output | Blocked by full app capture and live queue safety prerequisites. | D | Blocked |
| T10 | Detect where possible; manual fallback | No execution evidence on this candidate. | D | Not Tested |
| T11 | Correct perspective and page order | No execution evidence on this candidate. | D | Not Tested |
| T12 | Valid files; aligned searchable text when enabled | Baseline Android OCR fixture passed. iOS and alignment trials missing. | A, D | Partially Verified |
| T13 | Correct page count/order; originals intact | Independent JPEG PDF rendering passed. Strengthened native text-copy tests added. | H, D | Partially Verified |
| T14 | Actual size reported; target best effort; metadata policy honoured | Batch limits and ZIP overhead guard passed. UI/mixed provider cases open. | H, D | Partially Verified |
| T15 | Valid readable PDF; searchable text preserved where possible | Host raster PDF rendered successfully. Native compression and visual verification open. | H, D | Partially Verified |
| T16 | Library consistent; deletion confirmed | No execution evidence on this candidate. | D | Not Tested |
| T17 | File tools work offline; permission fallback | No execution evidence on this candidate. | D | Not Tested |
| T18 | Secure failure; no secret leakage | Consent, redirects, auth failure and response validation passed. Live TLS and secret lifecycle open. | H, D | Partially Verified |
| T19 | Bounded memory; no corrupt output; temp cleanup | Malformed response and bounded PDF controls passed. Device resource trials open. | H, D | Partially Verified |
| T20 | Accessible controls and readable layout | No execution evidence on this candidate. | D | Not Tested |
| T21 | Data retained; stable signing identity | No execution evidence on this candidate. | D | Not Tested |
| T22 | Record model, protocol, OS, result; no unsupported claims | Historical user report only. New trials blocked pending safety gates. | D | Blocked |
| T23 | Correct names, artifacts, identifiers and version | Build 6 baseline Android passed. New build tools and native packages need same-revision evidence. | CI above, D | Partially Verified |
| T24 | Correct job IDs/states; useful errors; no cross-queue cancellation | Grouped queue and duplicate ID tests passed. Real server permissions and changes open. | H, S, D | Partially Verified |
| T25 | Only requested job affected; no silent retry or cancellation guarantee for buffered pages | Original cancellation checks now pass. Physical behavior and native UI unverified. | H, D | Partially Verified |
| T26 | Explicit choice; no guessed driver for unsupported format; existing profiles untouched | Portable driver-rule tests passed. Profile retention and UI choice open. | H, S, D | Partially Verified |
| T27 | Credential-free read-only probe; no profile mutation or plaintext fallback; failure is not proof of no TLS support | No execution evidence on this candidate. | D | Not Tested |
| T28 | Correct page order/count; explicit image-only warning; originals retained; compression success only if smaller | Stronger Android page assertions added. Native outcomes pending at the time of writing. | A, D | Partially Verified |
| T29 | Review suggestion or manual fallback; valid corrected perspective; filters; PDF/JPEG readable | No execution evidence on this candidate. | D | Not Tested |
| T30 | Extractable aligned text; no visible overlay; correct appearance/page count; explicit failure for no text; original unchanged | No execution evidence on this candidate. | D | Not Tested |
| T31 | No unintended output or print; clear status; clean temporary files; original preserved | Swift temporary-directory and read limit tests passed. Termination and disk exhaustion open. | S, D | Partially Verified |
| T32 | Record exact model, transport, MIME and physical outcome; never certify brand as a whole | No new physical cross-brand output. Blocked by safety prerequisites. | D | Blocked |
| T33 | Each negative rejected, valid responses accepted, uncertain outcome classified safely, never auto-replayed. | 33/33 original and 107/107 extended host cases passed. Emulator disconnect test added. | H, D | Partially Verified |
| T34 | Correct copy passes; each invalid fixture fails. | Independent page checks, source hashes and negative controls added. Require emulator report. | D | Not Tested |
| T35 | No ambiguous cancellation, no stale selection, correct cancellation acknowledgement/status. | Duplicate-ID and cancellation controls passed on Swift/Linux. Final scoped-selection change needs next CI and UI tests. | S, D | Partially Verified |
| T36 | Bounded outputs, correct order, truthful failed/skipped counts, no source mutation. | Host count, byte and ZIP controls and Swift read limits passed. Full batch UI trials open. | H, S, D | Partially Verified |
| T37 | Reviewed SBOM/advisories and license notices; native compatibility evidence; blockers recorded. | Lint exposed 12 errors, fixes applied. NDK installation then blocked lint rerun. Dependency review open. | CI above, D | Partially Verified |
| T38 | Record timing/RSS/storage and crashes, original hashes intact, no duplicate job, no abandoned private temp. | Host timings recorded. Mobile stress and interruption trials outstanding. | H, D | Partially Verified |

