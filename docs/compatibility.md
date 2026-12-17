# Compatibility and verification

The goal is broad compatibility, not a claim that every printer works. A printer language and a connection protocol are different. Always check printer documentation before sending a raw stream.

| Feature | iOS development | Android development |
|---|---|---|
| IPP 1.1 / IPPS | Implemented | Implemented (Basic or no auth; system TLS) |
| RAW 9100 / LPD | Implemented, unverified | Implemented, unverified |
| DNS-SD discovery | IPP/IPPS, LPD, RAW ads | IPP/IPPS ads |
| CUPS Get-Printers | Implemented, server must expose it | Implemented, server must expose it |
| System AirPrint / Android print service | Platform print sheet | Platform print service |
| Brother brlaser | Existing verified hardware path; new version unverified | Shared encoder, unverified |
| Direct PDF | Implemented, printer must accept PDF | Implemented, printer must accept PDF |
| PCL 5 monochrome / PostScript | Experimental encoders | Experimental encoders |
| PWG Raster, URF, PCL XL, ESC/P-R, SPL/QPDL, Canon CAPT/UFR II | Planned or subject to licensing | Planned or subject to licensing |
| SMB, WSD, Bluetooth, USB OTG | Planned / OS limitations | Planned / OS limitations |

## Hardware evidence

- Brother DCP-1510 + Nokia G-0425G-B: physical iOS test page and document printing on v0.1; plain IPP, port 631, CUPS queue, authenticated raw Brother stream. Exact profile details are user-specific.
- Other models: not yet physically verified. Standard languages provide potential compatibility, not proof.
- Wi-Fi Direct: connect the phone to the printer's own Wi-Fi access point if the OS and printer support it, then discover or manually configure an endpoint.

## Report a compatible printer
Include model, firmware, transport, print language, paper/quality, version, and physical outcome. Do not include passwords, serial numbers, personal documents or private network addresses. Indicate whether the configuration was physically tested. 
