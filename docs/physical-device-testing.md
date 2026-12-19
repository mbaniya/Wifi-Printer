# Supervised physical test instructions

**Status: Blocked pending safety verification.** Historical successful output on the Brother DCP-1510/Nokia router does not prove the historical runaway blank-page root cause resolved. Do not start physical trials merely because a native build succeeded. No hardware was connected in this review.

## Prerequisites

1. Review exact candidate revision, Android/iOS CI and regression results, package/checksum identity, and confirm offline T05–T08, T24/T25, T33/T35 guard evidence. Compare both *mobile-generated* payloads using identical one-page synthetic text/gray-pattern documents and mock receiver, not just shared encoder output. Confirm one-page raster geometry/encoding/page termination, correct MIME, exactly one submission/test sheet, timeout unknown outcome and queue cancellation acknowledgement. If incomplete, remain blocked.
2. Verify the exact existing working reference profile privately; save settings and do not uninstall/update the working phone if signature mismatch. Use a spare device, no private documents, empty printer and server queues, known paper size and compatible driver.
3. Operator remains at printer with manual stop/cancel control available and manufacturer-approved power/shutdown procedure familiar; turn off app auto-submit/retry routines (none intended). One sheet initially. Do not leave unattended; ask another person to monitor queue if practical.

## First output and stop criteria

- Confirm one copy, simplex, no ranges beyond first page, known driver/MIME and explicit opt-in if plaintext. Start a **single** deliberate print. Inspect actual sheet count, visual content/orientation, time and queue entries. Accepted/Sent is not printed.
- Stop immediately for blank sheets, multiple output sheets, garbled print, wrong printer, unexpected queue entries or unexpected network delivery. Use the printer stop/cancel button and cancel the specific queue job if valid/unambiguous; stop the print server queue or disconnect its data connection if needed, following equipment instructions. Use safe manufacturer shutdown if output continues; avoid opening or touching hot/moving parts. Clear queued jobs and verify no stale output before restarting. Record the incident and suspend all further physical tests pending engineering review.
- If response times out, check queue and printer, never simply repeat request. If cancellation accepted, check job state and actual paper; buffered pages may continue. Do not cancel ambiguous IDs or another user's job.

## Expand only after one sheet passes

Repeat one synthetic photo, multi-page selected range (limited count), layout rotation, copies and supported duplex/color after single page success. Confirm queue permissions and specific cancellation first with a held/simulated job. Test same fixture from both platforms and representative different print languages/servers from [compatibility-matrix](compatibility-matrix.md). Independently test scanner/OCR/library/UI/accessibility with no printing.

| Case | Expected | Actual/status |
|---|---|---|
| T09/T22 reference Brother/Nokia | exactly one correct physical sheet on each candidate OS | Blocked |
| T03/T32 other transports/languages | correct output for documented exact configuration | Not Tested |
| T08/T25 queue cancellation | only selected job affected, accurate ack/status | physical Not Tested |
| T10/T11/T29 scanner | correct reviewable edges, filters, order | Not Tested |
| T12/T30 OCR | searchable text correct/aligned; offline | iOS Not Tested, Android partial emulator |
| T20 UI | readable/operable light/dark and screen readers | Not Tested |
| T21 upgrade | same signed identity, profiles/history retained | Not Tested |

Evidence template: execution date/time, test ID, expected, observed result and status, exact candidate SHA and artifact hash, phone OS/version/build, model/firmware, driver/MIME/protocol, queue and paper settings (redacted), expected/actual sheets, queue status, timings, evidence filename/log link and tester initials. Keep synthetic output only. Record failure precisely and add regression test before reopening acceptance.
