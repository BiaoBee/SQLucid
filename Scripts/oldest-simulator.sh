#!/bin/sh
# Prints the id of a simulator on the oldest available runtime of a platform, such as iOS, whose
# SQLite has the lowest limits. CI runs the tests there.
#
# Usage: Scripts/oldest-simulator.sh iOS

set -eu
platform=${1:?"usage: $0 iOS|tvOS|watchOS|visionOS"}

xcrun simctl list --json devices available | /usr/bin/python3 -c '
import json, re, sys
platform = sys.argv[1]
devices = json.load(sys.stdin)["devices"]
runtimes = []
for runtime, entries in devices.items():
    match = re.search(r"SimRuntime\.%s-([0-9-]+)$" % re.escape(platform), runtime)
    if match and entries:
        version = tuple(int(part) for part in match.group(1).split("-"))
        runtimes.append((version, entries[0]["udid"], entries[0]["name"]))
if not runtimes:
    sys.exit("no available %s simulator" % platform)
version, udid, name = min(runtimes)
print("%s on %s %s" % (name, platform, ".".join(map(str, version))), file=sys.stderr)
print(udid)
' "$platform"
