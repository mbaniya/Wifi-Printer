# Printer and platform compatibility

Reference [general compatibility](general-compatibility.md) and [earlier matrix](compatibility.md). Candidate covers capability-driven printer selection; no model-specific default changes or universal compatibility claims.

| Language / connection | Android 8+ | iOS 17+ | Verification and limitation |
|---|---|---|---|
| IPP 1.1 / IPPS | Basic/no auth, system TLS | Basic/Digest options, system TLS or independently verified explicit certificate pin | Partially Verified (host mock and Swift codec), live TLS/auth/permissions pending. |
| RAW / LPR | yes | yes | Not Tested physical. Explicit trusted-LAN consent; acknowledgement does not establish printed output. |
| USB & Bluetooth | experimental OTG printer class and paired SPP | not implemented; use server | Not Tested / iOS unavailable. BLE unsupported. |
| System print | Android Print Service | AirPrint | Not Tested candidate. OS handles spooling and copies. |
| Brother raster | 300 dpi, optional toner-saving | 300/600 dpi, optional toner-saving | Partially Verified host round trip, physical one known earlier configuration. |
| PCL5 monochrome | supported encoder | supported encoder | Partially Verified source/driver tests; PCL XL not equivalent; verify exact device interpreter. |
| PostScript | supported encoder | supported encoder | Partially Verified source/driver tests; language support required. |
| PDF | direct/laid-out PDF | direct/laid-out PDF | Partially Verified; requires actual PDF-aware printer/conversion server. |
| PWG / URF | grayscale | grayscale | Partially Verified byte roundtrip via CUPS; physical device format/resolution/options pending. |
| Other proprietary host-based printers | not guaranteed | not guaranteed | Unsupported without verified driver or compatible print server. |
| Wi-Fi Direct | manually join network | manually join network | Not Tested; dependent on local services. No dedicated vendor Wi-Fi setup. |

| Hardware case | Historical evidence | Candidate status / required outcome |
|---|---|---|
| Brother DCP-1510 + Nokia G-0425G-B USB print server | user-reported earlier successful output; historical iOS runaway blank-page incident root cause unconfirmed | Blocked until offline parity/format and simulated safety gates; supervise one page, record exact MIME, queue, firmware and sheet count. |
| standalone IPP/IPPS modern printer, trusted certificate | none verified physically | Not Tested; test capability, color/duplex only if supported, queue, TLS and cancellation. |
| PCL5 and PostScript device | none verified physically | Not Tested; select exact format, one sheet. |
| PWG and Apple Raster device | host decode only | Not Tested; compare geometry, polarity and MIME on real device. |
| CUPS server, alternate router and raw printer | none verified on candidate | Not Tested; verify supported URI, raw vs conversion queue. |
| Android USB OTG and paired Bluetooth SPP | none verified | Not Tested; compatible raw print language required. |

For each fixture record app SHA/build, OS/device, printer model/firmware, router/server firmware, transport, port/queue redacted, driver/MIME, paper, copies, actual physical count and outcome. No credentials, serials or private documents in shared logs. See [physical testing](physical-device-testing.md).
