#!/bin/sh
# Download the on-device model weights required by Neuroline into Models/.
# Model files are gitignored; see Models/README.md for details.
#
# Usage:
#   ./scripts/fetch-models.sh                 # download all models
#   ./scripts/fetch-models.sh whisper bge     # only selected models
#   ./scripts/fetch-models.sh --check         # verify existing files only
#
# Model names: whisper, bge, smollm (or "all")

set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
MODELS_DIR="$ROOT_DIR/Models"
CHECK_ONLY=0
ALL=0
WANT=""

if [ "${1:-}" = "--check" ]; then
    CHECK_ONLY=1
    shift
fi

if [ "$#" -eq 0 ]; then
    ALL=1
fi
for arg in "$@"; do
    WANT="$WANT $arg"
done

want() {
    [ "$ALL" -eq 1 ] && return 0
    for entry in $WANT; do
        [ "$entry" = "all" ] && return 0
        for model in "$@"; do
            [ "$entry" = "$model" ] && return 0
        done
    done
    return 1
}

sha256_of() {
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    elif command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        echo "error: neither shasum nor sha256sum is available" >&2
        exit 1
    fi
}

FAILED=0

fetch_model() {
    name="$1"
    url="$2"
    expected="$3"
    dest="$MODELS_DIR/$name"
    part="$dest.part"

    if [ -f "$dest" ] && [ "$(sha256_of "$dest")" = "$expected" ]; then
        echo "OK   $name (already present, checksum verified)"
        return 0
    fi

    if [ "$CHECK_ONLY" -eq 1 ]; then
        echo "FAIL $name (missing or checksum mismatch)" >&2
        FAILED=1
        return 0
    fi

    echo "GET  $name"
    # -C - resumes a partial download when possible; -f fails on HTTP errors.
    if ! curl -fL --retry 3 --retry-delay 2 -C - -o "$part" "$url"; then
        echo "FAIL $name (download failed)" >&2
        FAILED=1
        return 0
    fi

    actual=$(sha256_of "$part")
    if [ "$actual" != "$expected" ]; then
        echo "FAIL $name (checksum mismatch: expected $expected, got $actual)" >&2
        echo "     Removing partial file; re-run the script to try again." >&2
        rm -f "$part"
        FAILED=1
        return 0
    fi

    mv "$part" "$dest"
    echo "OK   $name (downloaded, checksum verified)"
}

mkdir -p "$MODELS_DIR"

if want whisper; then
    fetch_model "ggml-base.en.bin" \
        "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin" \
        "a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002"
fi

if want bge; then
    fetch_model "bge-small-en-v1.5-q8_0.gguf" \
        "https://huggingface.co/ggml-org/bge-small-en-v1.5-Q8_0-GGUF/resolve/main/bge-small-en-v1.5-q8_0.gguf" \
        "f046db1dc724cf4f6f0a0c5917e922823b73eb1d27b8f9a9c2797f7866974804"
fi

if want smollm; then
    fetch_model "SmolLM2-360M-Instruct-Q4_K_M.gguf" \
        "https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_K_M.gguf" \
        "2fa3f013dcdd7b99f9b237717fa0b12d75bbb89984cc1274be1471a465bac9c2"
fi

if [ "$FAILED" -ne 0 ]; then
    exit 1
fi

echo "Done. Model files are in $MODELS_DIR (gitignored — do not commit them)."
