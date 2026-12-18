#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
src=android/app/src/main/java/org/wifiprinter/mobile
if command -v javac >/dev/null; then
    javac -d "$tmp" "$src"/{JobOptions,StandardRaster}.java tests/StandardRasterTest.java
else
    java -m jdk.compiler/com.sun.tools.javac.Main -d "$tmp" "$src"/{JobOptions,StandardRaster}.java tests/StandardRasterTest.java
fi
java -ea -cp "$tmp" org.wifiprinter.mobile.StandardRasterTest
