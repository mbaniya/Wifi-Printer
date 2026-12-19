# WiFi Printer 0.9.0 Beta, build 6 — HOLD

The [development PR](https://github.com/mbaniya/Wifi-Printer/pull/13) remains a draft. Only isolated software testing is recommended. The public v0.2 APK and existing installations remain untouched.

## Acceptance gates

1. Run both [Android](https://github.com/mbaniya/Wifi-Printer/actions/workflows/android.yml) and [iOS](https://github.com/mbaniya/Wifi-Printer/actions/workflows/ios.yml) on the same candidate. Match the head SHA, all jobs, emulator and Simulator results, and artifact metadata. Use the latest PR checks to supplement the dated [test record](test-results.md). Superseded or cancelled jobs cannot close a gate.
2. Require all 33 supplied cases and added negative controls, offline driver tests and the server disconnect test. Capture the same one-page document through both actual app renderers and compare destination, operation, MIME, page count, dimensions, framing, polarity and termination. Demonstrate no replay under interruption and no cross-queue cancellation. Do not print while this evidence is incomplete.
3. Complete [physical acceptance](physical-device-testing.md), [compatibility coverage](compatibility-matrix.md), accessibility and [performance](performance-report.md). The historical blank-sheet incident remains open. Keep the Brother/Nokia setup as one reference among several.
4. Resolve the [security and license findings](security-review.md), including native library provenance and advisories, actual 16 KiB device behavior, TLS cases, secrets and cache cleanup. Preserve offline processing.
5. Recompute artifact hashes, verify the APK signing certificate against the intended installed build, and test signed upgrades and recovery on spare devices. An unsigned IPA requires authorized signing. A CI debug signature can differ across builds. Do not uninstall a working app to work around a mismatch.
6. Record unresolved limitations and obtain explicit release approval before publishing any binary, creating a release tag or replacing the public APK. Pause rollout on duplicate output, blank pages, data loss or credential leakage.

## Review index

[Requirements](software-requirements.md) · [Architecture](architecture.md) · [Feature matrix](feature-matrix.md) · [Plan](test-plan.md) · [Results](test-results.md) · [Defects](defect-register.md) · [Traceability](requirements-traceability.md) · [Installation](installation-guide.md) · [User manual](user-manual.md) · [Changes](changelog.md)
