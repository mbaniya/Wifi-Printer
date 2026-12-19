# Feature and evidence matrix

18 December 2026 — source and QA evidence at assessed commit 22def49cdc040577bcae4e94fadb365a2d586637, with candidate results tracked separately in [test-results](test-results.md). "Partially Verified" means implementation and narrower evidence, not acceptance; "Not Tested" denotes source presence without execution; "Blocked" denotes dependency/gate or unavailable capability. QA defects remain tracked in [defect register](defect-register.md).

| Scope | Android | iOS | Remaining acceptance / limitations |
|---|---|---|---|
| Discovery | DNS-SD, CUPS, manual | Bonjour, CUPS, manual | Not Tested; permissions, duplicate services, alternate router and manual fallback. |
| Profiles | CRUD, default, secure storage | CRUD, preferred, secure storage; Share separate | Not Tested; persistence, secret removal, upgrade. |
| Network transport | IPP/IPPS, RAW, LPR | IPP/IPPS (Basic/Digest options, explicit pin), RAW/LPR | Partially Verified via host IPP mocks and Swift codecs; real endpoints, TLS and cancellation. |
| Direct connection | experimental USB OTG/paired Classic SPP | Use network server or AirPrint | Not Tested; iOS direct not implemented, BLE not implemented. |
| Native system print | Android Print Service | AirPrint | Not Tested; OS sheet manages own options. |
| Printer languages | Brother, PCL5 mono, PS, PDF, PWG, URF | equivalent language menu | Partially Verified by shared encoder/decoder tests; compare mobile payloads and actual output, do not assume generic octet stream means supported. |
| Print layout | photos/PDF, test page, ranges, copies, paper, scale/rotation | same; 300/600dpi options | Partially Verified, 2,925 range combinations. Physical acceptance Blocked until safety gates. |
| Queue | IPP active jobs, selected cancellation and history | IPP live queue, last job/history | Partially Verified; malformed acknowledgements, uncertain delivery and duplicate IDs targeted by QA remediation. Physical queue permissions and stale identity tests required. |
| Scanner | camera/gallery, four-corner crop, perspective and filters, 1–10 pages, private library | VisionKit multi-page camera, library and filters | Not Tested on device; manual edge fallback, skew/lighting, page review and retake. iOS explicit custom gallery corner editor and Android auto-capture not guaranteed. |
| OCR | English Tesseract, text and searchable PDF | on-device Vision, searchable PDF/text | Android Partially Verified, English test fixture. iOS Not Tested. Non-ASCII text-layer limits Android, rotated/multi-page and alignment/opening require evidence. |
| PDF edits | selection, merge/remove/reorder, text-preserving and separate raster export | PDFKit selection/merge/reorder | Android Partially Verified, QA-03 test weakness; iOS Not Tested. Split via subset, not automatic one-file-per-page split; interactive/signature structure may be lost. |
| PDF compression | best-effort text rewrite and explicit raster flattening | PDFKit best-effort/flatten mode | Not Tested across realistic docs, smaller-only reporting and visual fidelity; no fixed compression ratio guarantee. |
| Image conversion | JPEG resize/quality, image to PDF | JPEG resize/quality, image to PDF | Android Partially Verified via emulator. No general PNG/format catalog or guaranteed target-size support in reviewed controls. |
| Batch | pick up to ten images or PDFs; JPEG ZIP/PDF, PDF rewrite summary; picker order | up to ten images or PDFs, reorder/delete, share copies | Android Partially Verified image+combined PDF fixture; verify 1/10/11, mixed failure/skip, bytes, cleanup, PDF compression. Mixed image/PDF input in one batch not offered. |
| Storage | scan library, history, SAF export | scan library, ShareLink, history, Share extension | Not Tested; general library renaming and lifecycle cleanup are open. |
| UX | native pastel theme and night colors, four tabs | SwiftUI pastel colors and navigation | Not Tested on device for TalkBack/VoiceOver, max font size, contrast and rotations. |
| Offline/no account | local document processing, bundled OCR model | local Vision/PDFKit | Partially Verified through host/source evidence, verify real airplane-mode usage and denial of permissions. |

Earlier successful Brother/Nokia physical output is historical user-reported evidence only. All physical and user-facing runtime cases must be associated with the new candidate revision, not inferred from portable unit tests.
