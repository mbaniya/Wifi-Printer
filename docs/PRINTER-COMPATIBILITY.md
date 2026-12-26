# Connection choices for this preview

| Route | What the app can do | Required check |
|---|---|---|
| IPP over HTTP | Submit through an approved unencrypted queue | Verify trusted Wi-Fi, known port, path and driver |
| IPPS | Use encrypted IPP with server certificate validation | Test the exact advertised hostname and trust chain |
| LPR / LPD | Send supported printer-ready data to a named queue | Check the server queue and printer language |
| RAW 9100 | Send a printer-ready stream | Socket writes cannot confirm paper output |
| Android Print | Publish opted-in saved IPP or IPPS queues | Enable service, verify selection, output and cancellation |
| Apple Print | Use Apple's native picker for compatible devices | A custom app profile is separate |
| AirScan | Request one flatbed JPEG | The scanner must expose the service and accept the selected format |

The Brother DCP-1510 behind a Nokia G-0425G-B previously worked with the owner's manual HTTP queue. The new builds require a fresh hardware check. Never send raw PDF to a legacy raster-only printer unless a server explicitly converts it.
