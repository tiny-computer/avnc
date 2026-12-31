#!/usr/bin/env bash
set -euo pipefail

# Prepare the JitPack environment for building the avnc library.
# JitPack can check out the repository with a special gitdir layout, so do not
# rely on `git submodule update` for fetching submodules.

git config --global --add safe.directory '*' || true

TOOLS="$PWD/.jitpack-tools"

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

# pkg-config is required by vcpkg's libjpeg-turbo port (vcpkg_fixup_pkgconfig).
if ! command -v pkg-config >/dev/null 2>&1; then
    echo "pkg-config not found; trying to install it..."
    if command -v apt-get >/dev/null 2>&1; then
        if [ "$(id -u)" -eq 0 ]; then
            apt-get update -y || true
            apt-get install -y --no-install-recommends pkg-config || true
        elif command -v sudo >/dev/null 2>&1; then
            sudo -n apt-get update -y || true
            sudo -n apt-get install -y --no-install-recommends pkg-config || true
        fi
    fi
fi

if ! command -v pkg-config >/dev/null 2>&1 && command -v apt-get >/dev/null 2>&1 && command -v dpkg-deb >/dev/null 2>&1; then
    echo "Extracting pkg-config locally..."
    APT_DIR="$TOOLS/apt"
    mkdir -p "$TOOLS/debs" "$TOOLS/sysroot" "$TOOLS/bin" "$APT_DIR/lists/partial" "$APT_DIR/cache/archives/partial"
    APT_OPTS=(-o "Dir::State::lists=$APT_DIR/lists" -o "Dir::Cache=$APT_DIR/cache" -o "Debug::NoLocking=1")
    (
        cd "$TOOLS/debs"
        pkgs=(pkg-config libglib2.0-0 libglib2.0-0t64 libpcre2-8-0 libmount1 libselinux1 zlib1g)
        for p in "${pkgs[@]}"; do
            apt-get download "$p" >/dev/null 2>&1 || true
        done
        if ! ls pkg-config*.deb >/dev/null 2>&1; then
            apt-get "${APT_OPTS[@]}" update >/dev/null 2>&1 || true
            for p in "${pkgs[@]}"; do
                apt-get "${APT_OPTS[@]}" download "$p" >/dev/null 2>&1 || true
            done
        fi
        for deb in *.deb; do
            [ -e "$deb" ] && dpkg-deb -x "$deb" "$TOOLS/sysroot"
        done
    )
    PKGCONF_BIN=$(find "$TOOLS/sysroot" -type f \( -name "pkg-config" -o -name "pkgconf" \) | head -n 1 || true)
    if [ -n "${PKGCONF_BIN:-}" ]; then
        PKGCONF_REL="${PKGCONF_BIN#"$TOOLS"/}"
        {
            echo '#!/usr/bin/env bash'
            echo 'ROOT="$(cd "$(dirname "$0")/.." && pwd)"'
            echo 'export LD_LIBRARY_PATH="$ROOT/sysroot/usr/lib/x86_64-linux-gnu:$ROOT/sysroot/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"'
            echo "exec \"\$ROOT/$PKGCONF_REL\" \"\$@\""
        } > "$TOOLS/bin/pkg-config"
        chmod +x "$TOOLS/bin/pkg-config"
        export PATH="$TOOLS/bin:$PATH"
    fi
fi

if ! command -v pkg-config >/dev/null 2>&1; then
    echo "Required host tool is missing: pkg-config" >&2
    exit 1
fi

if ! pkg-config --version >/dev/null 2>&1; then
    echo "pkg-config is not usable" >&2
    exit 1
fi

# 2. Ensure native dependencies are checked out.
fetch_submodule() {
    local sha="$1" path="$2" url="$3"
    echo "Fetching native dependency $path ($sha)"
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
