# Software requirements — 0.9.0 beta, Build 6

Requirements baseline: 18 December 2026, PR #13. The original [SRS](SRS.md) remains the product-intent record; this document reconciles it with the candidate scope. Requirements are not claims of implementation or acceptance. See [traceability](requirements-traceability.md) and [results](test-results.md).

## Functional scope

| ID | Acceptance requirement |
|---|---|
| FR-01 | Discover and deduplicate local advertisements; provide manual address, port and queue entry even when discovery is unavailable. |
| FR-02 | Add, edit, remove and select saved profiles; persist default selection, remove associated secrets on deletion and require fresh cleartext consent. |
| FR-03 | Offer IPP/IPPS, RAW and LPR; Android experimental USB OTG and paired Bluetooth Classic SPP. Explicitly limit unsupported paths. |
| FR-04 | Import PDF/photo/scan, preview page range, copies, paper, scale, orientation, margins and available color/duplex options. Correct actual page count. |
| FR-05 | Require compatible driver and MIME, valid bounded printer-ready data, single submission and one-copy test page. No speculative format switching. |
| FR-06 | Distinguish Preparing, Sending, Accepted, Processing, Completed, Cancelled, Failed and Unknown outcome; acceptance/transmission is not completion. Unknown delivery must warn and never automatically replay. Confirm and scope cancellation; reject ambiguous identities. |
| FR-07 | Camera/gallery document capture, edges and manual framing/crop, perspective correction, rotation and recoverable cancellation. |
| FR-08 | Preview and enhance scans; add, remove and reorder multiple pages; disclose unavailable filter options. |
| FR-09 | Offline OCR and text export; searchable PDFs with aligned invisible recognized text, no-text warning, correct appearance and count. Export available PDF and image formats. Android English model only. |
| FR-10 | Merge, split by selecting pages, reorder and remove PDF pages; preserve extracted text and geometry in text-preserving operations; retain original. |
| FR-11 | Image conversion/resizing, compression, quality adjustment and ordered batch processing; bounded count/bytes, report failed and skipped output. |
| FR-12 | PDF compression, preserve text where supported, warn before flattening, report smaller output only on actual reduction. |
| FR-13 | Local scan library, import/export, available sharing, removal, print history and bounded temporary storage. |
| FR-14 | Soft Pastel accessible navigation, light/dark, permission-specific fallback, offline document tools. |
| FR-15 | Useful read-only queue/capability/protocol diagnostics, credential-free IPPS probe, no passwords or document contents in exported diagnostics. |

## Nonfunctional acceptance

| ID | Acceptance requirement |
|---|---|
| NFR-01 | No mandatory account or cloud processing; user selects what is exported/printed; no telemetry. |
| NFR-02 | Keystore/Keychain credentials, secure deletion path, verified TLS by default, independently verified explicit pin only if chosen, no redirects or silent downgrade. Consent for cleartext on trusted LAN. Strict IPP version, media, ID, group, attribute, operation and end-marker validation; fail closed. |
| NFR-03 | Preserve inputs, use unique copies, clean temporary data, recover gracefully from corrupt/encrypted input, failed write, network loss, rotation and termination; never auto-replay uncertain print. |
| NFR-04 | Enforce per-operation bounds; measure elapsed time, memory and storage on oldest/current supported devices. Reject excessive input/output rather than uncontrolled work. No absolute latency guarantee until benchmarks. |
| NFR-05 | Screen-reader semantics, dynamic text, contrast, focus, non-color status and touch targets; portrait/landscape and permission flows tested. |
| NFR-06 | Maintain regression fixtures, dependency inventory, CI, versioned docs and test evidence against exact revision. |
| NFR-07 | Android 8/API 26+, iOS 17+, stable application identifiers and signed upgrade/rollback evidence; verify exact artifact metadata, signatures and hashes before release. |
| NFR-08 | Verify reference Brother DCP-1510/Nokia and representative additional printer configurations; no brand-wide guarantee. |

## Defect acceptance

QA-01: original 33 communication scenarios plus negative/boundary responses pass. QA-02: one request after server accepts and withholds its response; Unknown outcome and queue check. QA-03: per-page text, page count/order, orientation, original integrity, intentionally wrong output fails. QA-04: duplicate job IDs disable ambiguous cancellation; endpoint changes invalidate selection; mock cancellation confirms valid acknowledgements.

## Non-goals and constraints

No remote internet printing, vendor-proprietary unsupported languages, cloud OCR, BLE or iOS raw USB/Bluetooth support. Current implementation may not provide all features mentioned in SRS (e.g. scanner enhancement presets, targeted compression, PNG export, generalized document library). Open limitations remain recorded in the feature matrix. Keep public APK and installed profiles untouched pending explicit publication approval. Do not equate CI build success with physical printer acceptance.
