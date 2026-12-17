# WiFi Printer — Test plan
Version 1.0 | 2026-12-17 | All cases not run unless stated
## Strategy
Unit tests for codecs, drivers, transforms and models; mock IPP integration; UI tests; physical printer tests last. Preserve Android baseline APK and fixtures. Run CI on both platforms. Never repeat a physical iOS test until payload parity passes; operator present, one-page job, accessible cancel/power, queue cleared. Stop immediately on unexpected output.
| ID | Requirement | Procedure | Expected |
|---|---|---|---|
| T01 | FR-01 | Discover advertised printer twice; deny LAN permission | One profile candidate; useful fallback |
| T02 | FR-02 | Add/edit/default/delete; restart | Persist correct state; secret removed |
| T03 | FR-03 | Test each supported transport on actual hardware | Correct capability; unsupported disabled |
| T04 | FR-04 | Select PDF/image, range and copies | Preview and encoded page count match |
| T05 | FR-05 | Encode same one-page fixture on Android/iOS | Equivalent valid printer data and correct job framing |
| T06 | FR-05 | Mock wrong format, malformed payload | Block submission |
| T07 | FR-05/06 | Mock timeout after server accepts job | Unknown status; exactly one submission |
| T08 | FR-06 | Cancel pending job on mock and supported printer | Accurate status; no promise for buffered pages |
| T09 | FR-05 | After T05–08 pass, supervised one-page iOS print | Exactly one correct page; no runaway output |
| T10 | FR-07 | Scan skewed paper, low contrast, no paper | Detect where possible; manual fallback |
| T11 | FR-07/08 | Adjust corners, rotate, enhance, reorder/delete | Correct perspective and page order |
| T12 | FR-09 | Export 3 pages PDF/JPEG/PNG; OCR known text | Valid files; aligned searchable text when enabled |
| T13 | FR-10 | Convert images; merge/split/reorder PDFs | Correct page count/order; originals intact |
| T14 | FR-11 | Compress batch, target size and metadata removal | Actual size reported; target best effort; metadata policy honoured |
| T15 | FR-12 | Compress text and image-heavy PDFs | Valid readable PDF; searchable text preserved where possible |
| T16 | FR-13 | Save, rename, share, delete; restart | Library consistent; deletion confirmed |
| T17 | FR-14 | Airplane mode, deny camera/LAN, change theme | File tools work offline; permission fallback |
| T18 | FR-15/NFR-02 | Bad cert, redirect, auth failure, diagnostics | Secure failure; no secret leakage |
| T19 | NFR-03/04 | Large/malformed/encrypted file, disk full, cancel | Bounded memory; no corrupt output; temp cleanup |
| T20 | NFR-05 | Screen reader, large fonts, contrast | Accessible controls and readable layout |
| T21 | NFR-07 | Upgrade signed build with saved profiles | Data retained; stable signing identity |
| T22 | NFR-08 | Test Brother/Nokia and additional brands | Record model, protocol, OS, result; no unsupported claims |
| T23 | NFR-06/07 | Build both platforms, inspect package names and versions | Correct names, artifacts, identifiers and version |
## Exit criteria
All critical print safety/security tests pass, Android regression passes, both CI builds pass, no unresolved critical defects; physical compatibility results documented. Beta may list known noncritical limitations. Stable release requires signing and accessibility review. User-reported Android success is not a full test pass; iOS runaway printing is an open critical defect.
