#!/bin/bash
# Prints the UDID of an available simulator: the newest runtime of the
# platform, first device whose name starts with the prefix. The runner
# image's runtimes and device names change with Xcode updates, so CI
# looks them up instead of naming a model.
#
#   pick-simulator.sh iOS iPhone
#   pick-simulator.sh watchOS "Apple Watch"
set -euo pipefail
platform="$1"
prefix="$2"

xcrun simctl list devices available --json | python3 -I -c '
import json, re, sys
platform, prefix = sys.argv[1], sys.argv[2]
devices = json.load(sys.stdin)["devices"]
def version(runtime):
    match = re.search(r"SimRuntime\." + platform + r"-([\d-]+)$", runtime)
    return tuple(int(part) for part in match.group(1).split("-")) if match else None
runtimes = sorted((v, r) for r in devices if (v := version(r)) is not None)
for _, runtime in reversed(runtimes):
    for device in devices[runtime]:
        if device["name"].startswith(prefix):
            print(device["udid"])
            print(device["name"], "on", runtime.rsplit(".", 1)[-1], file=sys.stderr)
            sys.exit(0)
sys.exit(f"No {prefix} simulator for {platform}")
' "$platform" "$prefix"
