#!/usr/bin/env bash
# Portable Java regression; no printer, real socket or Android SDK needed.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
src="$repo/android/app/src/main/java/org/wifiprinter/mobile"
qa="$repo/tests/qa"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# On machines with only a Java runtime, invoke the compiler module directly.
java -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -d "$tmp" \
  "$src"/{Transport,JobOptions,IppJobs,RasterPdf,BatchLimits,PrintAttempt}.java \
  "$repo"/tests/{Options,IppJobs,RasterPdf,BatchLimits,PrintAttempt}Test.java "$qa"/*.java
cd "$tmp"
for t in BatchLimitsTest PrintAttemptTest OptionsTest IppJobsTest RasterPdfTest JpegFixtures PrinterQA IppResponseTest; do
  java -ea -cp . "org.wifiprinter.mobile.$t"
done
if [[ "${1:-}" == "--render-pdf" ]]; then
  "${PYTHON:-python3}" "$qa/render_fixture.py"
fi
