# Security notes for the development branch

The Android service is protected by BIND_PRINT_SERVICE. Only saved profiles explicitly opted into background printing are eligible. HTTP opt-in for the service persists per saved profile. Disable it before leaving a trusted network. A session-only approval in the main app remains separate. Nothing in the scanner automatically approves an HTTP printer.

Scanner clients request a single job, ignore alternate hosts in the returned job address, block redirects and cap the JPEG at 32 MB. A local advertisement is not authentication. Confirm the physical device before scanning sensitive documents. Device TLS validation remains enabled. An unencrypted scan is approved individually.

The share extension uses a separate sandbox. The app and service share the Android pending-job safety marker. The iOS extension and main app do not share that lock. Verify the physical queue across clients after a failed transfer.

Use synthetic review documents and clean devices. Do not upload user jobs, passwords or screenshots of private queues. Debug artifacts are for inspection only. Signed upgrade, credential removal and real network failure tests remain necessary.
