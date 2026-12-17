# WiFi Printer — Software Design Document
Version 1.0 | 2026-12-17 | Proposed architecture
## Architecture
Native Swift/SwiftUI iOS and native Android (existing Java implementation retained); shared C++ Brother driver and cross-platform fixtures. UI → use cases → domain models → platform adapters. Keep working Android print path intact; compare iOS output against it before changes.
| Module | Responsibility |
|---|---|
| UI | Soft Pastel, four tabs Home/Printers/History/Settings; accessible adaptive layouts |
| Printer repository | Profile CRUD, default, discovery deduplication, secure credential references |
| Discovery | DNS-SD/Bonjour, CUPS queues, platform-supported transports; manual fallback |
| Print coordinator | Capability check, preview, encode, validate, submit once, monitor/cancel |
| Transport | IPP/IPPS, RAW/LPR; USB/Bluetooth adapters where feasible |
| Scanner | Camera/gallery, quadrilateral detection, perspective transform, filters |
| Document tools | PDF assembly, merge/split/reorder, compression, OCR |
| Library | Local file metadata, atomic exports, history and cleanup |
| Diagnostics | Redacted errors, capability and job metadata |
## Data model
PrinterProfile(id,name,transport,host,port,queue,driver,format,credentialRef,default,options); Job(id,profileId,remoteJobId,status,pageCount,copies,createdAt,errorCode); Document(id,localURI,mimeType,size,pageCount,createdAt); ScanSession(id,pages[]); ScanPage(id,sourceURI,corners,rotation,filter,order); Preferences(theme,paper,quality,locale). Store credentials separately in Keychain/Keystore; do not persist plaintext consent. Deleting profile removes secret; history retains nonsecret snapshot. Schema version and migration tests required.
## Printing design
Compare Android/iOS request headers, IPP attributes, payload bytes, raster dimensions, page terminators and copies. Use golden fixtures and mock server; no physical print until validation. State machine: draft → validated → submitting → submitted → completed/failed/cancelled/unknown. Unknown never triggers automatic retry. Cancellation is best effort and may not stop already buffered pages.
## Scanner and files
iOS Vision/VisionKit; Android evaluate OpenCV/on-device ML Kit with offline and licensing checks. Detection returns normalized quadrilateral; manual crop and perspective correction; keep source until export or discard. OCR optional; preserve text in PDF compression; never silently rasterize searchable PDF. Temp output then atomic save; cancel cleans temp files.
## UI
Home: printer card, documents/photos/scan, image-to-PDF, compress image/PDF, additional PDF tools. Printers: discover/add/edit/manage/delete/default. Print preview and job status. Scanner: capture/crop/enhance/pages/export. History/library and Settings. Pastel palette #6355DC #292849 #E9E8FF #E0F2FF #E0F5E9 #FFEADC #FCE4EE #F7F8FC. Dynamic type and contrast testing. Additional PDF tools/library screens need detailed wireframes.
## Security and distribution
Local-only by default, scoped permissions, certificate validation, explicit trusted-LAN plaintext opt-in, no secrets in logs. Preserve app identifiers. WiFi Printer display name; WiFi-Printer.apk and WiFi-Printer-iOS-unsigned.ipa; semver tags. Stable signing key stored outside repo. Review release workflow and legacy names before release.
## Open decisions
Exact iOS USB/Bluetooth feasibility, PDF library licensing, OCR language support, performance limits and physical compatibility matrix. No new dependencies selected yet.
