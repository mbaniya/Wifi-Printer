# Troubleshooting virtual review and later device checks

- **No printers in the simulator** — local advertisements may not reach a hosted virtual device. Use the Office sample for visual review. Later, test actual discovery on the same Wi-Fi.
- **Android service enabled but no printer** — the profile must be saved with Show in Android Print enabled and use IPP or IPPS with a selected driver. Check the profile and reopen the other app's Print dialog.
- **TLS error** — check hostname, certificate and encrypted support. Do not disable certificate validation. A previously working trusted HTTP profile is an independent choice.
- **Unknown outcome** — stop. Inspect the queue and printer before clearing the safety lock. Do not use another app to resubmit.
- **Scanner unavailable** — check AirScan advertisement. Try Camera Scan if the router exposes only printing.
- **WiFi Printer absent from iOS sharing** — verify the signed build includes the extension. Share one PDF or image. Try Open In for the main app.
- **Downloads expired** — run Mobile visual review again for the development branch and use the new artifacts.
