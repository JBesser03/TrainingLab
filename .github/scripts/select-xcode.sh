#!/bin/bash
# Switches to the newest released Xcode 27 on the runner (Xcode_27.x.app),
# and keeps the image's default when there is none, for example while the
# image only carries a beta.
set -euo pipefail
newest=$(ls -d /Applications/Xcode_27.[0-9]*.app 2>/dev/null | sort -V | tail -n 1 || true)
if [ -n "$newest" ]; then
    sudo xcode-select --switch "$newest"
fi
xcodebuild -version
