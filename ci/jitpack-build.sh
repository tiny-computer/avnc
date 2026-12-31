#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
chmod +x gradlew

./gradlew :app:assembleRelease :app:publishToMavenLocal --no-daemon --console=plain
