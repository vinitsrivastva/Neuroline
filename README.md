# Neuroline

Neuroline — Never lose a thought. Never lose your privacy.

A private, on-device AI memory layer for your mind.

[Website](https://neuroline.app) · [App Store](https://apps.apple.com/app/id6767237483)

Neuroline is a native iOS app (iOS 18+, SwiftUI) for capturing thoughts by voice or text, recalling them by meaning, and reflecting on patterns over time. Transcription, embeddings, and semantic recall run on your device using Whisper (`whisper.cpp`), BGE embeddings (`llama.cpp`), and optional local generation. The repository also includes extensions for widgets, Live Activities, sharing, and a keyboard.

## The story behind Neuroline

Neuroline started in early 2025 with a simple frustration: I wanted my private conversations, thoughts, and ideas to stay with me instead of living on someone else's servers. What began as a personal experiment grew into a deeper exploration of on-device AI and personal memory — a system that helps you keep what matters, find it by meaning, and notice patterns over time while keeping your inner life on your own device.

Today Neuroline is shipped on the App Store, and I'm open-sourcing it so others can inspect how it works, learn from it, and build on it.

## Core features

- **Voice and text capture** — Dictate a thought with on-device transcription (`whisper.cpp` + Whisper `base.en`) or type it. Typing always works even if the speech model is missing.
- **Import and share** — Use the share extension to stage text, Markdown, HTML, RTF/RTFD, links, PDFs, and images; review, edit, and import selected notes with duplicate detection.
- **Timeline, search, and memory links** — Browse a local timeline, search saved thoughts, and let on-device embeddings link related memories and suggest tags/types.
- **Semantic recall** — Search by meaning over locally stored BGE embeddings (cosine similarity) and ask questions answered from your own memories with evidence, using local generation when available and template/rule-based fallbacks otherwise.
- **Reflection** — Surface recurring themes and evidence-backed patterns across your memories, refresh reflections within your plan's cadence, and go deeper on a single memory with guided reflection prompts.
- **Intentions, reminders, and surfaces** — Detect actionable intentions, set local reminders and notifications, pin thoughts to the small/medium Home Screen widget, and start Live Activities for reminders with an optional hide-text privacy mode.
- **Keyboard extension** — Search your memories from the Neuroline keyboard and insert them into any app, capture new thoughts, and dictate with iOS speech recognition (on-device recognition is requested when the device supports it). Requires enabling Full Access.
- **Privacy and data controls** — Export thoughts and insights as JSON or Markdown, delete all local data from Settings, inspect on-device model status, and review privacy/legal notices in the app.
- **Optional Pro** — Subscriptions are handled through RevenueCat. The free Starter tier's limits are controlled by Remote Config (bundled defaults: 20 thoughts, 1 recall per day, and 1 reflection refresh per week).

## On-device AI architecture

| Layer | Implementation |
|---|---|
| **Local storage** | SQLite via [GRDB](https://github.com/groue/GRDB.swift) at `Application Support/Neuroline/neuroline.sqlite`; embeddings, memory links, reflections, reminders, and pins live in local tables. Imported attachments are stored under `Application Support/Neuroline/ThoughtAttachments`. Extensions share staged imports, widget pin data, and a separate keyboard search index (`keyboard_index.sqlite`) through App Group `group.app.neuroline.mobile`. |
| **Transcription** | `whisper.cpp` compiled into `Frameworks/whisper.xcframework`, using `Models/ggml-base.en.bin` (Whisper `base.en`, English). Main-app voice capture is fully on-device. |
| **Embeddings and recall** | `llama.cpp` compiled into `Frameworks/llama.xcframework`, using `Models/bge-small-en-v1.5-q8_0.gguf`. Embeddings are stored in SQLite and ranked locally with cosine similarity. A local grounded-answer service builds recall answers from matching memories. |
| **Local generation** | Optional `Models/SmolLM2-360M-Instruct-Q4_K_M.gguf` via `llama.cpp` for generation/classification/tagging/query expansion when present. Otherwise template/rule-based services provide fallbacks. |
| **Reflection generation** | Rule/theme analysis identifies candidate patterns on device. Model refinement defaults to Apple Foundation Models (`FoundationModels` on iOS 26+ when available), with SmolLM2 as a DEBUG-only opt-in provider. By default, a reflection card is not presented as a completed model insight when model generation is unavailable; the UI shows a pending/build state instead. |
| **Feature control** | Firebase Remote Config supplies feature flags and kill switches (local generation, reflection generation, recall generation, import processing), free-tier limits, and update prompts, with safe bundled defaults when offline or unconfigured. |
| **Extensions** | WidgetKit (pinned thoughts), ActivityKit (Live Activities), share extension (payload staging via the App Group), and a custom keyboard extension (read-only SQLite search plus capture). |

If Firebase is not configured (for example, no GoogleService plist in the bundle), Firebase-backed services are skipped and the app continues with local defaults and local-only processing.

## Privacy-first philosophy

Neuroline is built around a simple rule: **your thoughts belong on your device**. The main app requires no account and has no cloud sync. Voice recordings, transcripts, thoughts, embeddings, memory links, reflections, reminders, and attachments are stored locally in the app's sandbox. Model inference runs locally, and your thoughts are not used to train AI models.

This is not a claim of "zero network communication." Some app functionality uses third-party services, and those calls are listed here explicitly:

- **Firebase Analytics** — app-open and screen-view events (screen names only; no thought content).
- **Firebase Crashlytics** — crash diagnostics and limited non-content context. The code explicitly excludes thought content, queries, transcripts, and model output.
- **Firebase Remote Config** — fetches feature flags, kill switches, free-tier limits, and update prompts; bundled defaults are used if unavailable.
- **RevenueCat** — subscription purchase, entitlement, restore, and management.
- **Apple / iOS services** — App Store links and subscription management, local notifications, widgets/Live Activities, and system speech recognition in the keyboard extension. Keyboard dictation requests on-device recognition when supported; otherwise iOS may use Apple's speech service.
- **Links you open** — the website and in-app privacy policy, terms, and legal attribution pages.

Your data controls stay in your hands: export thoughts and insights to JSON or Markdown, or delete all local data from **Privacy & Settings**. Delete-all clears the local database tables, reminders/pins and Live Activities, the keyboard index, and temporary voice WAV files.

Neuroline does not implement its own database encryption or biometric app lock; it relies on the iOS app sandbox and device file protection. See the in-app privacy notices for the full policy: [Privacy Policy](https://neuroline.app/privacy-policy) · [Terms](https://neuroline.app/terms-conditions) · [Legal attribution](https://neuroline.app/legal).

## What's in the repo (and what isn't)

| Component | In git? | How to get it |
|---|---|---|
| App source, Xcode project, extensions, tests | Yes | `git clone` |
| Prebuilt `Frameworks/llama.xcframework` & `whisper.xcframework` | Yes (committed binaries) | `git clone` — nothing extra needed to build |
| On-device model weights (`Models/*.gguf`, `Models/*.bin`) | **No** — too large; published by their authors | `./scripts/fetch-models.sh` — see [Models/README.md](Models/README.md) |
| `ThirdParty/` upstream `llama.cpp` / `whisper.cpp` checkouts | **No** — ~1.8 GB, only needed to rebuild the frameworks | `./scripts/fetch-thirdparty.sh` — see [Frameworks/README.md](Frameworks/README.md) |

**In short:** after cloning, run `./scripts/fetch-models.sh` before building so the AI features have their model files. `ThirdParty/` will not exist in your clone — that's expected; the app builds against the prebuilt frameworks, and you only fetch `ThirdParty/` if you want to inspect or rebuild them.

## Requirements

- macOS with Xcode 26 (project format `objectVersion = 77`; tested with Xcode 26.0.1)
- iOS 18.0+ simulator or device
- Network access to resolve Swift packages and download model weights
- ~450 MB free disk space for the models (~176 MiB if you skip the optional SmolLM2 model)
- Optional: iOS 26+ with Apple Foundation Models available for default generative reflection refinement

## Getting started

```bash
git clone https://github.com/vinitsrivastva/Neuroline.git
cd Neuroline

# 1. Download the on-device model weights into Models/ (not stored in git)
./scripts/fetch-models.sh

# 2. Open the project in Xcode
open Neuroline.xcodeproj
```

Swift Package dependencies (Firebase iOS SDK, GRDB, RevenueCat) resolve automatically on first open. Select the **Neuroline** scheme and run. To run on a physical device, set your own development team under **Signing & Capabilities** and make sure the App Group and extension entitlements match your team.

`Config/Dev.xcconfig` and `Config/Prod.xcconfig` select the environment-specific bundle ID, Firebase plist (`GoogleService-Info.plist` / `GoogleService-Info-Dev.plist`), and RevenueCat SDK key. The checked-in values are client-side identifiers for the current app builds; if you ship your own build, replace them with your own Firebase, RevenueCat, signing, and App Group configuration.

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

### Expected SHA-256 checksums

| File | SHA-256 |
|---|---|
| `ggml-base.en.bin` | `a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002` |
| `bge-small-en-v1.5-q8_0.gguf` | `f046db1dc724cf4f6f0a0c5917e922823b73eb1d27b8f9a9c2797f7866974804` |
| `SmolLM2-360M-Instruct-Q4_K_M.gguf` | `2fa3f013dcdd7b99f9b237717fa0b12d75bbb89984cc1274be1471a465bac9c2` |

`Models/` is a folder reference in the `Neuroline` app target, so files placed there are copied into `Neuroline.app/Models/` automatically at build time — no Xcode changes are needed. Filenames must match exactly. Only the English-only `ggml-base.en.bin` is supported; multilingual Whisper models are not bundled.

See **[Models/README.md](Models/README.md)** for the exact source URLs, manual `curl` commands, placement details, model notes, and runtime verification tips.

## Runtime behavior and limitations

- **Missing models degrade gracefully.** Without `ggml-base.en.bin`, voice transcription reports **Unavailable** in `ModelStatusService` (typing still works). Without `bge-small-en-v1.5-q8_0.gguf`, memory search/memory linking reports **Unavailable**. Without `SmolLM2`, template/rule-based fallbacks handle local generation paths.
- **Reflection provider availability.** The default reflection provider is Apple Foundation Models, available on iOS 26+ devices that support it. SmolLM2 is optional and disabled as a reflection provider by default (it can be enabled in DEBUG via `neuroline.reflection.provider = smolLM2` and `neuroline.reflection.enableSmolLM2Provider = true`). When model-backed reflection is unavailable, the UI shows a pending memory-building state unless fallback completed cards are explicitly enabled in DEBUG.
- **Remote Config / Firebase optionality.** Feature flags, kill switches, free-tier limits, and update prompts come from Firebase Remote Config. If Firebase isn't configured or the network is unavailable, bundled defaults are used. If a kill switch is on, the affected feature falls back or becomes unavailable as designed.
- **Local-only main-app data.** The main app has no account and no cloud sync; data lives in the app sandbox and is included in iOS device backups according to system settings. Delete-all removes local database tables, reminders/pins/Live Activities, keyboard index entries, and temporary voice WAV files; files you exported or saved elsewhere are not deleted. Attachment files and staged share-extension payloads are managed separately from the database tables.
- **Keyboard dictation** uses iOS `SFSpeechRecognizer` and requests on-device recognition when supported; it may use Apple's network speech service otherwise. The keyboard extension requires Full Access and the App Group entitlement.
- **No app-level encryption or app lock.** Neuroline relies on iOS app sandboxing and device file protection rather than custom database encryption, Keychain/biometric gates, or a passcode lock.
- **Network access is limited to the services listed in [Privacy-first philosophy](#privacy-first-philosophy).** The app does not upload audio or thought content for AI processing.

## Project layout

| Path | Contents |
|---|---|
| `Neuroline/` | Main app source (SwiftUI, on-device AI services, capture/recall/reflection, privacy settings) |
| `Neuroline.xcodeproj/` | Xcode project |
| `NeurolineWidget/`, `NeurolineActivity/`, `NeurolineShareExtension/`, `NeurolineKeyboard/` | App extensions (widgets, Live Activities, share/import, keyboard) |
| `Frameworks/` | Prebuilt `llama.xcframework` and `whisper.xcframework` binaries (committed — no source checkout needed to build) |
| `Models/` | Local model weights (gitignored; see [Models/README.md](Models/README.md)) |
| `Config/` | Dev/Prod build settings and client configuration |
| `scripts/` | Helper scripts to fetch model weights and pinned upstream sources |
| `ThirdParty/` | Local checkouts of `llama.cpp` and `whisper.cpp` (gitignored; only needed to rebuild `Frameworks/`, see [Frameworks/README.md](Frameworks/README.md)) |
| `NeurolineTests/`, `NeurolineUITests/` | Tests |
| `THIRD_PARTY_NOTICES.md` | Third-party attribution and license notices |

## Prebuilt llama.cpp / whisper.cpp frameworks

`Frameworks/llama.xcframework` and `Frameworks/whisper.xcframework` are prebuilt binaries committed to the repo, so you **do not** need `llama.cpp` or `whisper.cpp` sources to build the app.

If you want to inspect or rebuild them, fetch the pinned upstream commits (exact commits listed in [Frameworks/README.md](Frameworks/README.md)):

```bash
./scripts/fetch-thirdparty.sh   # shallow-clones into ThirdParty/ (gitignored)
```

Rebuild steps, dSYM notes, and licensing/attribution are in [Frameworks/README.md](Frameworks/README.md) and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Contributing

Contributions, bug reports, and ideas are welcome.

- **Open an issue first for large changes** so the approach can be discussed before you invest time.
- **Keep Neuroline private and on-device.** Changes must not upload thought content, transcripts, audio, embeddings, or model output to external services, and must not add training on user data.
- **Respect the repository boundaries.** Do not commit model weights (`Models/*.gguf`, `Models/*.bin`), `ThirdParty/`, `DerivedData`, build artifacts, `xcuserdata`, `.DS_Store`, or secrets/signing credentials.
- **Use your own development configuration** (signing team, Firebase project, RevenueCat keys, App Group) for forks and App Store builds; don't overwrite shared production configuration in a pull request.
- **Test locally** with the relevant unit/UI tests in Xcode and include screenshots or screen recordings for UI changes.
- **Update documentation** when you change features, models, dependencies, network behavior, or setup steps (including this README, `Models/README.md`, `Frameworks/README.md`, and `THIRD_PARTY_NOTICES.md` as applicable).

For security-sensitive reports, please contact the maintainer privately through GitHub rather than opening a public issue.

## Third-party acknowledgements

Neuroline is built on open-source software and assets. Full attribution and license texts are in **[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)**.

- **llama.cpp** (MIT) — prebuilt `Frameworks/llama.xcframework`, pinned at `f9f33654a63d6a39bf6059b4f96c125ded827728`
- **whisper.cpp** (MIT) — prebuilt `Frameworks/whisper.xcframework`, pinned at `fc674574ca27cac59a15e5b22a09b9d9ad62aafe`
- **Firebase iOS SDK** (Apache-2.0), **GRDB.swift** (MIT), **RevenueCat purchases-ios-spm** (MIT) — Swift Package dependencies
- **Manrope** and **Instrument Serif** fonts (SIL Open Font License 1.1)
- **Model weights** (not distributed in this repository): Whisper `ggml-base.en.bin` (MIT), BGE small en v1.5 (MIT), SmolLM2-360M-Instruct (Apache-2.0) — see [Models/README.md](Models/README.md)

## License

No open-source license has been added to this repository yet. A license should be selected and added before public release; the recommended choice is **MIT** (or **Apache-2.0** if an explicit patent grant is preferred). Until a license is added, the repository is not licensed for reuse or redistribution.

## Links

- **Website:** <https://neuroline.app>
- **App Store:** <https://apps.apple.com/app/id6767237483>
- **Privacy Policy:** <https://neuroline.app/privacy-policy>
- **Terms & Conditions:** <https://neuroline.app/terms-conditions>
- **Legal attribution:** <https://neuroline.app/legal>
- **Source:** <https://github.com/vinitsrivastva/Neuroline>
