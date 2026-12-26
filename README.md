# Neuroline

Private, on-device AI memory layer for your mind — capture thoughts by voice or text, recall them by meaning, and reflect on patterns over time.

Neuroline is a native iOS app (iOS 18+, SwiftUI) with on-device transcription (Whisper via `whisper.cpp`), local text embeddings, and optional local text generation (via `llama.cpp`). The repo also contains app extensions for widgets, Live Activities, sharing, and a keyboard.

## Requirements

- macOS with Xcode 26 (project format `objectVersion = 77`)
- iOS 18.0+ simulator or device
- Network access to download Swift packages and model weights
- ~450 MB free disk space for the models (or ~180 MB if you skip the optional SmolLM2 model)

## Getting started

```bash
git clone <your-fork-or-repo-url> Neuroline
cd Neuroline

# 1. Download the on-device model weights into Models/ (not stored in git)
./scripts/fetch-models.sh

# 2. Open the project in Xcode
open Neuroline.xcodeproj
```

Swift Package dependencies (Firebase, GRDB, RevenueCat) resolve automatically on first open. Select the **Neuroline** scheme and run. To run on a physical device, set your own development team under **Signing & Capabilities**.

## Model files (required)

Neuroline needs on-device model weights to enable voice transcription and semantic recall. **Model files are not committed to this repository** — they are gitignored and must be downloaded locally into `Models/` at the repo root.

| File in `Models/` | Used for | Required? | Size | License |
|---|---|---|---|---|
| `ggml-base.en.bin` | Voice transcription (Whisper `base.en`) | Yes | ~141 MiB | MIT |
| `bge-small-en-v1.5-q8_0.gguf` | Embeddings for semantic recall / memory search | Yes | ~35 MiB | MIT |
| `SmolLM2-360M-Instruct-Q4_K_M.gguf` | Optional on-device reflection / generation | Optional | ~258 MiB | Apache-2.0 |

Fetch them with the script (verifies SHA-256 checksums):

```bash
./scripts/fetch-models.sh              # all three models
./scripts/fetch-models.sh whisper bge  # required models only
./scripts/fetch-models.sh --check      # verify what is already in Models/
```

`Models/` is a folder reference in the `Neuroline` app target, so files placed there are copied into `Neuroline.app/Models/` automatically at build time — no Xcode changes are needed. Filenames must match exactly.

See **[Models/README.md](Models/README.md)** for the exact source URLs, SHA-256 checksums, manual `curl` commands, placement details, and runtime verification tips.

## Project layout

| Path | Contents |
|---|---|
| `Neuroline/` | Main app source (SwiftUI, on-device AI services, capture/recall/reflection) |
| `Neuroline.xcodeproj/` | Xcode project |
| `NeurolineWidget/`, `NeurolineActivity/`, `NeurolineShareExtension/`, `NeurolineKeyboard/` | App extensions |
| `Frameworks/` | Prebuilt `llama.xcframework` and `whisper.xcframework` binaries |
| `Models/` | Local model weights (gitignored; see [Models/README.md](Models/README.md)) |
| `Config/` | Dev/Prod build settings |
| `ThirdParty/` | Local checkouts of `llama.cpp` and `whisper.cpp` used to build the frameworks (gitignored) |
| `docs/` | UX/UI and store metadata docs |
| `NeurolineTests/`, `NeurolineUITests/` | Tests |

## Notes

- All AI processing for transcription, embeddings, and optional generation runs on device; model weights are never uploaded.
- If a model file is missing, voice capture or semantic search will report as unavailable in `ModelStatusService`, and optional local generation falls back to templates/default providers.
