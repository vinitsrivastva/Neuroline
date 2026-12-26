#!/bin/sh
# Fetch the upstream llama.cpp and whisper.cpp sources used to build the
# prebuilt xcframeworks in Frameworks/.
#
# You do NOT need this for a normal app build — Frameworks/*.xcframework are
# already committed. Run this only if you want to inspect or rebuild them.
#
# Usage:
#   ./scripts/fetch-thirdparty.sh

set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TP_DIR="$ROOT_DIR/ThirdParty"

fetch_repo() {
    name="$1"
    url="$2"
    commit="$3"
    dir="$TP_DIR/$name"

    if [ -d "$dir/.git" ] && [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" = "$commit" ]; then
        echo "OK   $name already at $commit"
        return 0
    fi

    if [ -e "$dir" ]; then
        echo "error: $dir exists but is not at commit $commit." >&2
        echo "       Move or remove it (including build-* folders) and re-run." >&2
        return 1
    fi

    echo "GET  $name @ $commit"
    mkdir -p "$dir"
    git -C "$dir" init -q
    git -C "$dir" remote add origin "$url"
    git -C "$dir" fetch --depth 1 origin "$commit"
    git -C "$dir" checkout -q --detach FETCH_HEAD
    echo "OK   $name checked out at $commit"
}

mkdir -p "$TP_DIR"

fetch_repo "llama.cpp" \
    "https://github.com/ggml-org/llama.cpp.git" \
    "f9f33654a63d6a39bf6059b4f96c125ded827728"

fetch_repo "whisper.cpp" \
    "https://github.com/ggml-org/whisper.cpp.git" \
    "fc674574ca27cac59a15e5b22a09b9d9ad62aafe"

echo "Done. Sources are in $TP_DIR (gitignored — do not commit them)."
echo "Rebuild instructions: Frameworks/README.md"
