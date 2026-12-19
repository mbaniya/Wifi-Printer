"""Choose an available, idle iPhone simulator at or above the app's iOS deployment target."""
import json
import re
import sys

candidates = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    match = re.fullmatch(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+)-(\d+)(?:-\d+)?", runtime)
    if not match or int(match[1]) < 17:
        continue
    for device in devices:
        if device["name"].startswith("iPhone") and device["state"] == "Shutdown" and device.get("isAvailable"):
            candidates.append((int(match[1]), int(match[2]), device["udid"]))
if not candidates:
    sys.exit("No idle iOS 17+ iPhone simulator available")
print(max(candidates)[2])
