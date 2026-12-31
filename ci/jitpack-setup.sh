#!/usr/bin/env bash
set -euo pipefail

# Prepare the JitPack environment for building the avnc library.
# JitPack can check out the repository with a special gitdir layout, so do not
# rely on `git submodule update` for fetching submodules.

git config --global --add safe.directory '*' || true

# 1. Host tools required by vcpkg.
missing_tools=()
for tool in curl zip unzip tar g++ make; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        missing_tools+=("$tool")
    fi
done

if [ "${#missing_tools[@]}" -gt 0 ]; then
    echo "Missing host tools: ${missing_tools[*]}"
    if command -v apt-get >/dev/null 2>&1; then
        if [ "$(id -u)" -eq 0 ]; then
            apt-get update -y || true
            apt-get install -y --no-install-recommends "${missing_tools[@]}" || true
        elif command -v sudo >/dev/null 2>&1; then
            sudo -n apt-get update -y || true
            sudo -n apt-get install -y --no-install-recommends "${missing_tools[@]}" || true
        fi
    fi
fi

for tool in curl zip unzip tar g++ make; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Required host tool is missing: $tool" >&2
        exit 1
    fi
done

# pkg-config is optional for our ports (libjpeg-turbo/libressl).
if ! command -v pkg-config >/dev/null 2>&1; then
    echo "pkg-config not found; continuing without it."
fi

# 2. Ensure git submodules are checked out.
fetch_submodule() {
    local sha="$1" path="$2" url="$3"
    echo "Fetching submodule $path ($sha)"
    rm -rf "$path"
    mkdir -p "$path"
    git -C "$path" init -q
    git -C "$path" remote add origin "$url"
    if git -C "$path" fetch --depth 1 origin "$sha" >/dev/null 2>&1; then
        git -C "$path" checkout -q FETCH_HEAD
    elif git -C "$path" fetch origin "$sha" >/dev/null 2>&1; then
        git -C "$path" checkout -q FETCH_HEAD
    else
        git -C "$path" fetch origin
        git -C "$path" checkout -q "$sha"
    fi
}

if [ ! -f extern/libvncserver/CMakeLists.txt ]; then
    fetch_submodule cc4be40b5b5a9327974d1eeb52f445db44abf801 extern/libvncserver https://github.com/gujjwal00/libvncserver.git
fi

if [ ! -f extern/vcpkg/scripts/buildsystems/vcpkg.cmake ]; then
    fetch_submodule e2bafb1c06518df2e996a2028bdea86f9736d5cb extern/vcpkg https://github.com/gujjwal00/vcpkg.git
fi

echo "JitPack setup completed."
