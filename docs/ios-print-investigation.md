# WiFi Printer — iOS printing incident investigation
2026-12-17–18 | Previously critical; printing recovered in user smoke test | Root cause unconfirmed
Historical report: continuous blank pages after an iOS test page; Android worked and discovered the printer. On 18 December the user confirmed the second iOS installation prints photos and the test page successfully. If runaway output recurs, stop, clear the queue and disconnect the printer if necessary.
## Static source findings
- ios/App/PrintConf.swift lines 26,350,399–402: defaults to octet-stream, offers CUPS raw. Android MainActivity.java lines 70,370–373 offers both as distinct driver choices. User screenshot subsequently showed Android Brother raster (CUPS raw).
- iOS send lines 481–550 checks chosen driver and address, renders and submits; no mandatory capability/payload validation before print. Validate Job is separate. No explicit retry loop in this function; transport/server retries still unverified.
- iOS test page retains copies state (lines 145,227,354); Android also allows copies. Both cap total at 100, which does not prevent a malformed stream from causing runaway output.
- iOS Raster.swift lines 147–229 builds grayscale/bit raster and native driver output; Android MainActivity.java lines 240–326 uses different bitmap rendering. Need compare identical synthetic raster inputs, dimensions, stride, polarity, page count and termination.
- iOS IPP.swift lines 190–203 appends document after attributes. Android Transport.java lines 19–49 uses independent IPP implementation. Compare captured mock requests, URI, format, auth and framing.
## Hypotheses (not confirmed)
Wrong MIME/queue filtering; wrong driver or raster framing; retained copies; transport/server replay. Do not claim a specific cause until evidence.
## Next steps
1. Obtain redacted screenshots of working Android and failing iOS profile (driver, format, DPI, paper, copies, queue, protocol; no passwords).
2. Add offline payload export for synthetic test only; compare shared driver output and decoded page count.
3. Mock IPP server counts requests, tests auth challenge, timeout and redirect; ensure no replay on ambiguous outcome.
4. Implement safe test mode, mandatory compatibility gate and cancellation where supported.
5. Supervised one-page physical test only after offline gates pass; stop immediately on unexpected output.
No developer-operated hardware test or build executed in the original investigation.

## 18 December 2026 — recovered working baseline
- First iOS installation: user confirms printing worked; screenshot shows CUPS raw, IPP HTTP, port 631, Preemptive Basic and explicit plaintext consent. Exact installed commit and DPI not established.
- Second iOS installation: user confirms photos and test page now print with Brother raster and Binary (application/octet-stream). Other visible connection settings match the first installation. Credentials and private network details intentionally omitted.
- This establishes a working configuration, not a proven root cause. Do not switch the user's saved MIME choice automatically. Preserve the Android APK and current iOS installation while developing.
- Remaining smoke tests: one-page PDF, two-page PDF, selected page, document copies, scale, rotation, history/status, profile persistence, share sheet and discovery. Proceed in increasing complexity and stop on abnormal output. Queue access and secure IPPS remain unverified.
- Development branch: force one sheet for diagnostic tests and require explicit Home confirmation; add codec regression test for both MIME types, case-preserved URI and unchanged payload. Full UI, physical and CI verification pending.
- Next: implement live Get-Jobs and Cancel-Job with capability/permission checks, then simplified printer management and Soft Pastel confirmation UI. Keep this incident open until regression gates pass.
