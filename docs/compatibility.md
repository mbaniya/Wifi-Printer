# WiFi Printer compatibility

Choose the connection first, then a language the printer accepts. A router that forwards raw bytes cannot translate PDF into a host-based printer language.

| Capability | iOS 17+ | Android 8+ |
|---|---|---|
| IPP 1.1 and IPPS | Basic, Digest challenge, optional certificate pin | Basic or no authentication, system TLS |
| RAW 9100, LPR/LPD | Manual and discovered | Manual and discovered |
| Discovery | DNS-SD, CUPS Get-Printers | DNS-SD, CUPS Get-Printers |
| System print sheet | AirPrint | Android Print Service |
| USB cable to phone | Use a network print server | Experimental OTG printer class 7, protocols 1 and 2 |
| Bluetooth | No direct Bluetooth transport | Experimental paired Classic SPP only |
| Direct PDF | Colour preserved, media, colour and sides requests via IPP | Rendered PDF with IPP media, colour and sides requests |
| Brother raster | 300 or 600 dpi, optional toner saving | 300 dpi, optional toner saving |
| PCL 5 mono, PostScript | Experimental | Experimental |
| PWG Raster and Apple Raster (URF) | 8-bit grayscale, simplex | 8-bit grayscale, simplex |
| Layout | A4, A5, Letter, rotation, 25–100% scale | A4, A5, Letter, rotation, 25–100% scale |
| Input | Files, Photos, Open In, Share extension, multi-page camera scan | Files, Share, Open With, single camera photo |
| Printer profiles | Device Keychain, separate Share profiles | Android Keystore, session-only USB selection |

Select the required resolution and paper in the printer as well. IPP servers can ignore requests. Use one copy at a time for odd-page duplex jobs. Select copies and duplex again in the system print sheet if you use that path. Documents up to 32 MB and 20 PDF pages are supported, with up to 10 copies, 100 output pages and 48 MB of encoded data per direct job. Smaller jobs are recommended on memory-constrained devices and in the iOS extension.

## Hardware evidence

The earlier iOS app physically printed on a Brother DCP-1510 via a Nokia G-0425G-B USB print server. For that setup, select Brother raster, 300 dpi, A4, IPP port 631 and the actual CUPS queue. Match the job format and login mode to the working profile. Permit cleartext only on trusted Wi-Fi. Other models and v0.2 require device testing.

Automated tests use CUPS to decode sample pages in both grayscale formats. A separate decoder checks the Brother stream. Physical testing is still needed for each printer.

Wi-Fi Direct works by joining the printer's Wi-Fi first. Support depends on its print service. The app does not implement SMB print spooling, WS-Print, Bluetooth LE, proprietary vendor conversion or remote scanner control. Phone camera capture is independent of the printer scanner.

## Report a test

Include model, firmware, transport, print language, paper, app version and physical results. Omit passwords, serial numbers, personal documents and private addresses.
