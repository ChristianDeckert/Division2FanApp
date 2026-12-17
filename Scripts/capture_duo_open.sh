#!/usr/bin/env bash
#
# Captures the App Store screenshots of the open iPhone Duo (inner display, landscape).
#
# XCTest screenshots of the inner display come out black, so AppStoreScreenshotTests logs
# "APPSTORE-DUO-SHOT <name>" at each screen and this script takes the picture with simctl.
# Start it before the test and stop it (Ctrl-C) when the test has finished.
#
# Usage: Scripts/capture_duo_open.sh <simulator udid> <output dir>
# Needs ImageMagick (`magick`): App Store Connect rejects screenshots with an alpha channel.

set -euo pipefail

udid="${1:?simulator udid}"
out="${2:?output dir}"
mkdir -p "$out"

# The inner display is the integrated screen with the 2007-pixel short edge.
display="$(xcrun simctl io "$udid" enumerate | awk '
    /Screen ID:/ { id = $3 }
    /Screen Type: Integrated/ { integrated = 1 }
    /Pixel Size:/ { if (integrated && $0 ~ /2007/) print id; integrated = 0 }' | head -1)"
if [ -z "$display" ]; then
    echo "error: no inner display found on $udid" >&2
    exit 1
fi

echo "Watching $udid (inner display $display) for screenshot markers..."
xcrun simctl spawn "$udid" log stream --style compact --predicate 'eventMessage CONTAINS "APPSTORE-DUO-SHOT"' |
while IFS= read -r line; do
    name="$(sed -nE 's/.*APPSTORE-DUO-SHOT ([A-Za-z0-9-]+).*/\1/p' <<<"$line")"
    [ -n "$name" ] || continue
    # The test waits 5 s after the marker; let animations settle first.
    sleep 1.5
    raw="$out/$name.raw.png"
    xcrun simctl io "$udid" screenshot --type=png --display="$display" "$raw" >/dev/null
    magick "$raw" -alpha off "$out/$name.png"
    rm "$raw"
    echo "captured $name"
done
