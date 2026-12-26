# On-device models

Neuroline runs its AI features with models that live entirely on the device.
The model weights are **not committed to this repository** — they are several hundred MB, exceed GitHub's file-size limits, and are published separately by their authors.

This folder is where the files must be placed. Everything here (except this README) is gitignored.

## Which models are used

| File (place in `Models/`) | Used for | Required? | Size | Source | License |
|---|---|---|---|---|---|
| `ggml-base.en.bin` | Voice transcription (Whisper `base.en`, via whisper.cpp) | **Yes** — voice capture | 147,964,211 bytes (~141 MiB) | [ggerganov/whisper.cpp](https://huggingface.co/ggerganov/whisper.cpp/blob/main/ggml-base.en.bin) | MIT |
| `bge-small-en-v1.5-q8_0.gguf` | Text embeddings for semantic recall and memory links (via llama.cpp) | **Yes** — memory search | 36,685,152 bytes (~35 MiB) | [ggml-org/bge-small-en-v1.5-Q8_0-GGUF](https://huggingface.co/ggml-org/bge-small-en-v1.5-Q8_0-GGUF) | MIT |
| `SmolLM2-360M-Instruct-Q4_K_M.gguf` | Optional on-device reflection / text generation (via llama.cpp) | Optional | 270,590,880 bytes (~258 MiB) | [bartowski/SmolLM2-360M-Instruct-GGUF](https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF) | Apache-2.0 |

### Notes

- **Filenames must match exactly.** The app resolves the files by name from `WhisperModelConfig`, `LlamaEmbeddingModelConfig`, and `LlamaGenerationModelConfig`.
- **Whisper:** only the English-only `ggml-base.en.bin` is supported. Do not bundle multilingual models such as `ggml-base.bin` (kept in `ModelsUnused/` locally and not copied into the app).
- **BGE** is an embedding-only model; it is never used for text generation.
- **SmolLM2 is optional.** Without it the app still builds and runs; local generation falls back to templates / the default reflection provider. In DEBUG builds it can be enabled with the `UserDefaults` keys `neuroline.reflection.provider = smolLM2` and `neuroline.reflection.enableSmolLM2Provider = true`.

## Quick start

From the repository root:

```bash
# Download all three models and verify their SHA-256 checksums
./scripts/fetch-models.sh

# Or only the required models (Whisper + BGE, ~176 MiB)
./scripts/fetch-models.sh whisper bge

# Verify files already in Models/
./scripts/fetch-models.sh --check
```

## Manual download

If you prefer `curl`, download from the exact sources below:

```bash
curl -L -o Models/ggml-base.en.bin \
  https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin

curl -L -o Models/bge-small-en-v1.5-q8_0.gguf \
  https://huggingface.co/ggml-org/bge-small-en-v1.5-Q8_0-GGUF/resolve/main/bge-small-en-v1.5-q8_0.gguf

curl -L -o Models/SmolLM2-360M-Instruct-Q4_K_M.gguf \
  https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_K_M.gguf
```

### Expected SHA-256 checksums

| File | SHA-256 |
|---|---|
| `ggml-base.en.bin` | `a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002` |
| `bge-small-en-v1.5-q8_0.gguf` | `f046db1dc724cf4f6f0a0c5917e922823b73eb1d27b8f9a9c2797f7866974804` |
| `SmolLM2-360M-Instruct-Q4_K_M.gguf` | `2fa3f013dcdd7b99f9b237717fa0b12d75bbb89984cc1274be1471a465bac9c2` |

## Where and how to place them

1. Put the files in the repository-root **`Models/`** folder — the one next to `Neuroline.xcodeproj`, not `Neuroline/Models/`.
2. Nothing else is required in Xcode. `Models` is already a folder reference in the `Neuroline` app target's **Copy Bundle Resources** build phase, so every file in this folder is copied automatically into `Neuroline.app/Models/` at build time. Do not add the files individually to the project or change target membership.
3. Rebuild the app (if you previously built without the models, do a clean build or delete the app from the simulator/device).
4. At runtime the app looks for each file inside the bundle's `Models/` directory first (falling back to the bundle root), so the resulting layout is:

   ```
   Neuroline.app/
   └── Models/
       ├── ggml-base.en.bin
       ├── bge-small-en-v1.5-q8_0.gguf
       └── SmolLM2-360M-Instruct-Q4_K_M.gguf
   ```

5. To confirm the app picked them up:
   - `ModelStatusService` reports voice transcription and memory search as **Ready** once a model exists.
   - In DEBUG builds the console prints lookup results, e.g. `📦 Expected GGUF file: bge-small-en-v1.5-q8_0.gguf` and `✅ Bundle lookup succeeded for local embedding model.`

## Do not commit the models

Model files are ignored via `.gitignore`. Verify with `git status` before committing — `Models/` should show only this README. Large model binaries belong in a download step (as above) or in a GitHub Release, never in normal git history.
