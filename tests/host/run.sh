#!/usr/bin/env bash
# Copyright (C) 2026 Heino Schneider <Pikeomanic@users.noreply.github.com> -- GPL-3.0-or-later, see LICENSE in the repository root.
#
# Host smoke test for the real QML UI of asteroid-gpxhike (no watch needed).
#
# Copies src/qml into a temporary directory, replaces the type-level enum
# constants of the AsteroidOS/QtPositioning types by literals (pure-QML stub
# types cannot expose C++-style enums: MceDisplay.DisplayOn -> 1,
# WallClock.Minute -> 1, PositionSource.SatellitePositioningMethods -> 1,
# PositionSource.UnknownSourceError -> 2 = its Qt 6 value) and runs
# tests/host/uitest.qml against the stub modules in tests/host/stubs with
# the host Qt from the AsteroidOS SDK.
#
# Needs the stub libGLESv2.so.2 in /tmp/qt-gl (see the header of
# tests/gpxtest.qml for how to create it).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SDK="${SDK:-/usr/local/oecore-x86_64/sysroots/x86_64-oesdk-linux}"
WORK="$(mktemp -d /tmp/gpxhike-ui.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/qml"
cp "$HERE"/../../src/qml/*.qml "$HERE"/../../src/qml/*.js "$WORK/qml/"
cp "$HERE/uitest.qml" "$WORK/"
sed -i \
    -e 's/MceDisplay\.DisplayOn/1/g' \
    -e 's/WallClock\.Minute/1/g' \
    -e 's/PositionSource\.SatellitePositioningMethods/1/g' \
    -e 's/PositionSource\.UnknownSourceError/2/g' \
    "$WORK"/qml/*.qml

cd "$WORK"
QT_PLUGIN_PATH="$SDK/usr/lib/plugins" \
QML2_IMPORT_PATH="$HERE/stubs:$SDK/usr/lib/qml" \
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
LD_LIBRARY_PATH=/tmp/qt-gl \
"$SDK/usr/bin/qml" uitest.qml 2>&1 | grep -v '^Fontconfig'
