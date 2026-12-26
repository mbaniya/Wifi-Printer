#!/usr/bin/env bash
# Run on macOS with one booted iPhone simulator and the extracted preview.
set -euo pipefail
folder=${1:-.}
screen=${2:-Home}
case "$screen" in
  Home|Office|Preview|Printers|Settings|Crop|History|Setup|Scanner) ;;
  *) echo "Unknown review screen" >&2; exit 1 ;;
esac
device=$(xcrun simctl list devices booted -j | python3 -c '
import json,sys
devices=[d["udid"] for group in json.load(sys.stdin)["devices"].values() for d in group if d["name"].startswith("iPhone")]
if len(devices)!=1: sys.exit("Boot exactly one iPhone in Simulator.")
print(devices[0])')
bundle=com.mbaniya.PrintConf
if ! xcrun simctl get_app_container "$device" "$bundle" app >/dev/null 2>&1; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  ditto -x -k "$folder/Simulator.zip" "$tmp"
  xcrun simctl install "$device" "$tmp/PrintConf.app"
else
  echo "Using the existing app. Choose a fresh Simulator to test another build."
fi
args=()
case "$screen" in Office|Preview|Printers) args=(-host office.invalid);; esac
xcrun simctl launch --terminate-running-process "$device" "$bundle" "Review$screen" ${args[@]+"${args[@]}"}
