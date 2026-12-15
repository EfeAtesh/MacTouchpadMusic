#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
swiftc -module-cache-path "$PWD/build/cache" Scales.swift Layout.swift Playback.swift Language.swift Instrument.swift Trackpad.swift MIDI.swift Test.swift -o build/test
build/test
