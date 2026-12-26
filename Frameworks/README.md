# Prebuilt XCFrameworks

`Frameworks/` contains prebuilt binaries of two upstream open-source projects,
compiled for Apple platforms. **These binaries are committed to this repository,
so you do not need the upstream source checkouts to build or run the app.**

| Framework | Upstream project | Pinned commit | Built from | License |
|---|---|---|---|---|
| `whisper.xcframework` | [ggml-org/whisper.cpp](https://github.com/ggml-org/whisper.cpp) | `fc674574ca27cac59a15e5b22a09b9d9ad62aafe` (2026-04-20) | On-device transcription | MIT |
| `llama.xcframework` | [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) | `f9f33654a63d6a39bf6059b4f96c125ded827728` (2026-04-28) | On-device embeddings and generation | MIT |

License texts and attribution: [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md).

## whisper.xcframework

On-device transcription. Includes all seven Apple slices produced by upstream
`build-xcframework.sh` (iOS device/simulator, macOS, tvOS device/simulator,
visionOS device/simulator), each with a `dSYMs` bundle for crash symbolication.

## llama.xcframework

On-device embeddings and generation via llama.cpp. Tracks only the two iOS
slices (`ios-arm64`, `ios-arm64-simulator`) to keep the repo smaller. Each slice
includes a `dSYMs/llama.dSYM` bundle so Xcode archives validate UUIDs for
Crashlytics/App Store Connect. If you replace the framework binaries, regenerate:

```bash
./Frameworks/generate-llama-dsyms.sh
```

Then commit the updated `dSYMs` folders.

**Note:** The prebuilt `llama` binary was compiled without debug info, so these
dSYMs satisfy archive requirements but may not provide line-level symbols inside
llama.cpp. For full symbolicated crashes, rebuild llama with
`DEBUG_INFORMATION_FORMAT = dwarf-with-dsym` and regenerate.

## ThirdParty source checkouts

The upstream sources live in `ThirdParty/` locally, which is **gitignored** — it
contains ~1.8 GB of upstream history, build folders, and artifacts that should
not be committed. Fetch the pinned commits with:

```bash
./scripts/fetch-thirdparty.sh
```

This creates shallow checkouts of `ThirdParty/llama.cpp` and
`ThirdParty/whisper.cpp` at the exact commits listed above.

## Rebuilding the frameworks

Only needed if you want to update the bundled libraries. Requires Xcode's
command-line tools and CMake.

```bash
./scripts/fetch-thirdparty.sh
```

### whisper.cpp

```bash
cd ThirdParty/whisper.cpp
./build-xcframework.sh
# Output: build-apple/whisper.xcframework (all Apple slices + dSYMs)

rm -rf ../../Frameworks/whisper.xcframework
cp -R build-apple/whisper.xcframework ../../Frameworks/whisper.xcframework
```

### llama.cpp

The upstream script builds all Apple slices. This repo only tracks the two iOS
slices, so after the full build, package just those:

```bash
cd ThirdParty/llama.cpp
./build-xcframework.sh
# Output: build-apple/llama.xcframework (all Apple slices)

xcodebuild -create-xcframework \
  -framework build-ios-device/framework/llama.framework \
  -framework build-ios-sim/framework/llama.framework \
  -output build-apple/llama-ios.xcframework

rm -rf ../../Frameworks/llama.xcframework
cp -R build-apple/llama-ios.xcframework ../../Frameworks/llama.xcframework
cd ../../Frameworks
./generate-llama-dsyms.sh
```

Then commit the updated `Frameworks/*.xcframework` folders (and update the
pinned commits in `scripts/fetch-thirdparty.sh`, `Frameworks/README.md`, and
`THIRD_PARTY_NOTICES.md`).
