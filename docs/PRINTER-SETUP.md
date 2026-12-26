# Set up the Brother DCP-1510 and Nokia G-0425G-B

During virtual review use the sample Office Printer only. The steps below are for a later physical check.

- Keep your working router settings and queue path. Do not reset the profile to experiment with discovery.
- Join the same non-guest network. Find nearby printers lists advertised services. If the router is absent, add its local address manually and use the exact known working port and queue.
- Retain IPP over HTTP and the exact working driver for the baseline. Approve unencrypted use only on trusted Wi-Fi. A TLS error is a separate issue. Do not accept an untrusted certificate or silently change protocol.
- Use one marked A4 sheet and one copy. Check margins, orientation and queue state. Stop immediately if output is blank or delivery is uncertain. Never send another page until the queue is clear.
- Check AirScan separately. The router must expose the scanner independently of printing.

See [Android system printing](ANDROID-PRINT-SERVICE.md), [iOS sharing](IOS-INTEGRATION.md) and [scanner limitations](SCANNING.md).
