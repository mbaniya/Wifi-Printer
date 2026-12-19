# WiFi Printer — beta user manual

For Android 8+ and iOS 17+. Development preview; actual supported features and testing limits in [feature matrix](feature-matrix.md). Do not try unsupervised printing on this candidate; follow [physical-device-testing.md](physical-device-testing.md). File tools work without adding a printer.

## Setup and print

- Join trusted local Wi-Fi; for USB printer on a router, identify the exact print server queue from its settings or a working computer. In Printers use discovery or Add printer; enter address, port and queue manually if needed.
- Prefer IPPS where available. Confirm plaintext only for trusted LAN and if you accept unencrypted documents/authentication. Use independently verified certificate fingerprint only if iOS pinning is needed. Read-only IPPS probe is not proof the server does or does not support TLS.
- Select a compatible language explicitly: Direct PDF only for PDF-aware queue, PCL5 for PCL5-capable printer (not PCL XL), Brother raster for confirmed compatible printer, PS/PWG/URF only if actually supported. Generic raw MIME does not identify language. Save/edit/select/remove profiles; remembering password is optional; deletion removes stored secret through platform storage path.
- Choose PDF/photo, camera or saved scan; review page preview, selected pages, paper, scale, rotation and copies. Some color/duplex options depend on device/format. Use one copy for test sheet. Verify the target and confirmation; after approval start exactly one job. System print fallback opens OS-specific options.
- Acknowledgement or Sent/Accepted is not proof of paper output. If outcome is Unknown or the printer disconnected after sending, check printer and queue before any retry; never immediately submit again. Refresh IPP queue, select an unambiguous active job, confirm cancellation and check actual printer. Buffered pages may still print. RAW/LPR/USB/Bluetooth have limited queue visibility.
- History shows local job metadata; clear when no longer needed. Do not include passwords, private addresses or documents in public bug reports.

## Scanner, image, OCR and PDF

- Open Scan & library; capture using camera or import where supported. Review edge/crop suggestion, correct corners manually where available, adjust enhancement, inspect each page, reorder/remove where offered, then save PDF/JPEG or add to private scan library. On iOS VisionKit provides the camera review/crop interface. This is phone-camera capture, not control of a physical scanner.
- Image tools: choose image, set max side/quality, compress as JPEG or convert to PDF. Compare actual sizes; never expect guaranteed target size. Save separately.
- OCR: choose photo or supported PDF, recognize offline, review text, save text or searchable PDF. Android English model is bundled; non-ASCII searchable-layer support is limited. Recognized text can be wrong; compare with original. Scanned PDF contains an image and invisible text, not preserved vector graphics.
- PDF tools: add documents, select/reorder/remove pages and choose text-preserving output; split by selecting desired subset and export a new copy. For compression use best-effort rewrite first; smaller output only. Explicitly choose raster flattening only if image-only rendering is acceptable; signatures, annotations/forms, links and structure may not survive copying/compacting. Preserve original documents, verify output before sharing.
- Batch: choose up to 10 images or 10 PDFs in one group (32 MiB combined input/48 MiB output). Check order; Android uses selection order, iOS allows reordering. Resize/quality, JPEG batch export or combined PDF; best-effort PDF compression skips non-smaller results and reports failures. Save/share results only after reviewing. Unsupported file, limit, low storage or error: reduce batch and retry the document operation only, never confuse this with retrying a print.
- Scan library local files are separate from print history. Delete unwanted saved scans explicitly and clear temporary data where appropriate. iOS Share extension keeps its own profiles/history; remove there too. Exported documents and system/share providers are outside app's private storage guarantees.

## Help, limits and privacy

Direct print limits reviewed: 32 MiB input, up to 20 PDF pages, 10 copies, 100 output sheets, 48 MiB encoded job; specialized tools have different caps (see [performance report](performance-report.md)). Use smaller jobs for constrained devices. Use files offline, no account or online OCR needed. UI follows pastel palette/system appearance; accessibility and device behavior remain under verification. If app reports error, preserve source, collect only anonymized case details and contact maintainers via repository issues.
