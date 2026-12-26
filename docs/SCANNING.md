# Scanning

**Camera Scan** opens phone capture and library tools. For manual correction drag the four corners. The opposite corner of the view holds a magnified detail during dragging. Check the orientation before export. The iOS photo editor applies the displayed rotation selection when confirming. Camera quality, OS permissions and edge accuracy require device tests.

**Printer Scan** searches for AirScan services advertised as _uscan or _uscans on the local network. Place one sheet on the flatbed. Select the device and approve one scan. HTTP requires explicit unencrypted approval. The client requests a 300 dpi colour JPEG, reads the returned job identifier and polls that job's NextDocument path. A temporary busy response retries page retrieval only. A second scan is never automatically submitted.

The received JPEG goes to preview. On Android open More options and choose Save scan as JPEG. On iOS use Save scan to Files. A print-only USB router does not expose the flatbed. Authenticated scan servers, document feeders, WSD and capability negotiation are outside this scan path. A device that advertises AirScan may not support the fixed settings. Check the device after a timeout before requesting another scan.
