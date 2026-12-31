#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
chmod +x gradlew

TOOLS="$PWD/.jitpack-tools"
if [ -d "$TOOLS/bin" ]; then
    export PATH="$TOOLS/bin:$PATH"
fi

./gradlew :app:assembleRelease :app:publishToMavenLocal --no-daemon --console=plain
