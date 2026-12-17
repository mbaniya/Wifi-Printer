#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cxx="${CXX:-c++}"
"$cxx" -std=c++14 -Wall -Wextra -Werror ios/Driver/PrintDriver.cpp ios/Driver/brlaser/job.cc ios/Driver/brlaser/line.cc tests/driver_test.cpp -o "$tmp/encode"
"$cxx" -std=c++14 tests/brdecode.cc -o "$tmp/decode"
"$tmp/encode" "$tmp/job.prn"
"$tmp/decode" "$tmp/job.prn" "$tmp/page"
python3 - "$tmp" <<'PY'
import pathlib,sys
p=pathlib.Path(sys.argv[1])
pages=sorted(p.glob('page-*.pbm'))
assert len(pages)==2
expected=bytearray(0 if r==7 else (r*17+c*3)%256 for r in range(103) for c in range(312))
expected[311]=255
for f in pages:
    header, pixels=f.read_bytes().split(b'\n',1)
    assert header==b'P4 2496 103',header
    assert pixels==expected, f
print("PASS: two-page Brother raster encode/decode round-trip")
PY
