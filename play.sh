#!/bin/sh
set -eu
cd "$(dirname "$0")"
./build.sh
exec ./build/Tını.app/Contents/MacOS/Tini
