#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror ios/Driver/PrintDriver.cpp ios/Driver/brlaser/job.cc ios/Driver/brlaser/line.cc tests/PayloadTest.cpp -o "$tmp/preflight"
"$tmp/preflight" "$tmp/job.prn"
