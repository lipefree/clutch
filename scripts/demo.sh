#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/demos docs

# Compile the demo against Clutch's actual shortcuts and overlay, without starting a second service.
swiftc -swift-version 6 -parse-as-library -target "$(uname -m)-apple-macosx13.0" \
    Sources/Clutch/{Keybinding,OverlayPanel,OverlayView,Yabai}.swift \
    scripts/{Demo,DemoRenderer,focus-move,resize,spaces,fullscreen}.swift -o .build/demos/clutch-demo
exec .build/demos/clutch-demo "$@"
