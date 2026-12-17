# WiFi Printer — iOS printing incident investigation
2026-12-17 | Critical | Root cause unconfirmed
User reports continuous blank pages after iOS test page; Android works and discovers printer. Do not resend iOS jobs. Cancel/clear router queue and disconnect printer if necessary.
## Static source findings
- ios/App/PrintConf.swift lines 26,350,399–402: defaults to octet-stream, offers CUPS raw. Android MainActivity.java lines 70,370–373 offers both as distinct driver choices. Actual successful Android profile format unknown.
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
No hardware test or build executed in this investigation.
