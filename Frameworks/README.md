# Prebuilt XCFrameworks

## whisper.xcframework

On-device transcription. Includes dSYM bundles per slice for crash symbolication.

## llama.xcframework

On-device embeddings and generation via llama.cpp.

**dSYMs:** Each slice includes `dSYMs/llama.dSYM` so Xcode archives validate UUIDs for Crashlytics/App Store Connect. If you replace the framework binaries, regenerate:

```bash
./Frameworks/generate-llama-dsyms.sh
```

Then commit the updated `dSYMs` folders.

**Note:** The prebuilt `llama` binary was compiled without debug info, so these dSYMs satisfy archive requirements but may not provide line-level symbols inside llama.cpp. For full symbolicated crashes, rebuild llama with `DEBUG_INFORMATION_FORMAT = dwarf-with-dsym` and regenerate.
