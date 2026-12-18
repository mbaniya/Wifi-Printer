# General printer and router compatibility
Status: development baseline, 2026-12-18. No universal compatibility claim.

## Scope
WiFi Printer targets local printing across old and modern printers, standalone network devices, router USB print servers, and dedicated print servers. Document tools work without printer setup or network access. The Brother DCP-1510/Nokia combination is one regression fixture, never a global default. User-confirmed print results are not equivalent to broad model certification.

## Capability matrix
| Device / server family | Candidate paths | Required evidence | Physical status |
|---|---|---|---|
| Legacy host-based Brother monochrome | Verified bundled model encoder; IPP raw/binary, compatible USB/RAW/LPR | Exact model and printer-ready data; queue MIME behavior | DCP-1510/Nokia user-reported successful, current baseline |
| PCL 5 laser printers | PCL 5 monochrome via IPP/RAW/LPR | Actual PCL 5 support, not PCL XL or a generic brand | Untested |
| PostScript devices | PostScript via supported transport | Explicit interpreter/queue support | Untested |
| PDF-aware printer or converting print server | PDF via supported transport | Actual PDF acceptance/conversion | Untested |
| Driverless IPP printers | PWG Raster, URF or PDF | Supported format, media, resolution and job options | Untested |
| Router USB servers | IPP, LPR or RAW if exposed | Router firmware supports printing; exact port/queue and native format or server conversion | One Nokia model only |
| CUPS or other dedicated servers | IPP/IPPS, server-defined queues | Queue capabilities and conversion verified | Untested beyond baseline router |
| Direct USB OTG or paired Bluetooth SPP | Android raw transport | Device interface and supported print language | Untested |
| Proprietary host-based, ESC/P, GDI, CAPT or other unsupported languages | None guaranteed | New verified encoder or compatible server-side conversion | Unsupported until validated |

## Setup rules
1. Discover advertised DNS-SD services; manual address/queue is always available. Never equate USB storage support with router printing.
2. Query capabilities without printing when IPP is available. Model matching is restricted to the known Brother family; other recommendations rely on advertised formats, not manufacturer guesses. Generic octet-stream or CUPS raw does not identify a language. PCL XL is not PCL 5.
3. Keep existing saved driver and MIME choice. Suggestions are not proof of physical printer compatibility. A queue may advertise a format it cannot convert on legacy hardware. Unknown raw queues require user-selected confirmed driver. No blind automatic format switching or retry.
4. Prefer verified TLS IPPS; do not silently downgrade. Explicit session consent for legacy plaintext; never disable certificate validation globally. No credentials or document data in diagnostic exports. Plaintext legacy protocols cannot be made encrypted by the app alone.
5. Validate and submit once; distinguish queue acceptance from actual printed output. Live IPP queue queries request only the user's active jobs; servers may refuse or ignore attributes. Cancel a selected job only after confirmation. Cancellation cannot recall buffered pages. RAW/LPR/USB/Bluetooth do not imply queue visibility.
6. Test one sheet first; stop if abnormal output. Validate PDF, page range, copies, rotation, dimensions, persistence and status. Record manufacturer/model, router/server firmware, OS, transport, MIME, language and outcome; redact private details.

## Expansion gates
Add representative physical fixtures for HP-compatible PCL, PostScript, driverless PWG/URF, generic raw print server, alternate router firmware, and direct Android connections. Verify offline document processing independently. Do not publish supported-model claims solely from encoder unit tests or advertised capabilities.

## Preview behavior added 18 December 2026
Discovery presents a candidate print language but requires the user to select it explicitly for a new setup. A read-only IPPS probe uses system certificate validation and no credentials, on the selected queue/port, without editing the saved profile. Authentication-required responses and certificate failures do not prove that the server lacks TLS; use the appropriate verified IPPS endpoint and credentials in normal setup. HTTP consent and queue/format selection remain separate decisions.
