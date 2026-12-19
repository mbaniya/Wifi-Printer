# Performance and reliability report

18 December 2026 — source constraints and host smoke measurements only. No Android device or iPhone memory/storage measurements available in this review.

## Measured evidence

| ID | Environment / fixture | Expected | Actual | Status |
|---|---|---|---|---|
| PERF-H01 | Linux JDK 21, C++, CUPS, PIL/PyMuPDF; original archive at assessed revision | Finish host fixture suite; preserve console evidence | 4.915 s elapsed, 119652 KiB maximum child RSS, exit 1 (nine IPP regression failures expected on baseline) | Failed (functional); timing measured |
| PERF-H02 | Same host archive, interim repaired transport | 33 mocks + range/JPEG rendering pass | 5.418 s elapsed, 133652 KiB maximum child RSS, exit 0 | Passed (host fixture); device performance Not Tested |

The timed script includes compilation and multiple tools, reports largest child RSS rather than app peak total process memory, and is a single measurement per snapshot. These numbers are not an app benchmark and should not be taken as a statistically meaningful regression or improvement. Raw log files were recorded as baseline-timed.log and candidate-archive-timed.log in engineering scratch; results are transcribed here, exact current candidate test evidence in [test results](test-results.md). Historical Android emulator document tests ran on API35; their success does not establish memory, storage or latency budgets.

## Source bounds

| Tool | Input and output bounds (reviewed code) | Caveat |
|---|---|---|
| Direct print | 32 MiB input; 20 PDF pages, 10 copies/100 output pages, 48 MiB job | Memory depends on raster resolution and native encoders; iOS extension requires smaller jobs. |
| Android PDF tools | 32 MiB combined input/40 selected pages; bounded RasterPdf and text output, variant-specific size limits | PDF parser/decompression may allocate before caps. |
| iOS PDF/OCR | PDF edits 32 MiB combined input; compression up to 20 pages, OCR up to 10 PDF pages, result checks | PDFKit/Vision memory, processing and cancellation budgets unmeasured. |
| Batch both | 1–10 input files, 32 MiB combined, 48 MiB resulting data; candidate ZIP output guard and bounded iOS input read | Check archive overhead, failed/mixed files, repeated outputs. |
| Scan library | 128 MiB private library quota each OS; Android 10-page session, iOS VisionKit up to 20 | Full camera image decode and process-kill cleanup unmeasured. |

## Device test protocol (T19, T31, T36, T38)

Use supported older and current spare devices, record OS/build/model/RAM/storage and versions. Use deterministic synthetic photos (e.g., 4000×3000), PDF labels and mixed/invalid/password-protected fixtures; never edit originals. Measure three cold and three warm runs using Android Studio Profiler/adb meminfo and iOS Instruments Allocations/VM Tracker; record wall time, peak RSS/PSS, scratch bytes before/after, output bytes, CPU and UI stalls. Extract text/render images and SHA-256 originals before/after. Record baseline and candidate under same conditions. Predetermine device-specific memory and latency budgets after initial benchmark runs; no fixed arbitrary passing time.

| ID | Procedure | Expected | Actual / status |
|---|---|---|---|
| PERF-D01 | 1/20-page PDFs; 20/21 and 40/41 for tool-specific caps | bounded valid result, overflow rejected | Not Tested |
| PERF-D02 | high resolution photos, rotated and malformed image | bounded decode, correct orientation or explicit error | Not Tested |
| PERF-D03 | batch 1/10/11, 32 MiB input, 48 MiB output, mixed failures | report counts/order, no partial corrupt output; exceed rejected | Not Tested |
| PERF-D04 | nearly full storage, repeated exports, interrupted write and cleanup | no overwrite/loss; no persistent abandoned cache | Not Tested |
| PERF-D05 | network interruption before/after submission and disconnected printer | failed preflight or uncertain outcome, one request and no auto-replay | Partially Verified host mock only; device/server run Not Tested |
| PERF-D06 | rotation, backgrounding, app kill/relaunch, 10 repeated operations | no crash, duplicate print or stale controls; explicit recovery | Not Tested |
| PERF-D07 | corrupted/protected PDF, very large dimensions, low memory | bounded clean rejection; source bytes intact | Not Tested |

Log date, revision, case ID, fixture digest, device, status and supporting evidence. No resource limits are a substitute for stress testing: use parser timeouts/isolation where feasible, incremental bounded reads and writes, session-aware cleanup, and cancellation tokens for long-running workers in follow-up. Physical testing and release acceptance remain gated.
