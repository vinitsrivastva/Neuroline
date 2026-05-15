#!/bin/bash
# Regenerate dSYM bundles for llama.xcframework (required for App Store archives).
# Run after replacing or rebuilding the xcframework binaries.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)/llama.xcframework"

generate() {
  local slice="$1"
  local binary="$ROOT/$slice/llama.framework/llama"
  local out_dir="$ROOT/$slice/dSYMs"
  if [[ ! -f "$binary" ]]; then
    echo "skip: missing $binary"
    return
  fi
  mkdir -p "$out_dir"
  dsymutil "$binary" -o "$out_dir/llama.dSYM"
  echo "$slice:"
  dwarfdump --uuid "$binary"
  dwarfdump --uuid "$out_dir/llama.dSYM"
}

generate "ios-arm64"
generate "ios-arm64-simulator"

echo "Done. Commit the dSYMs folder under each xcframework slice."
