# Third-Party Notices

Neuroline is built with open-source software. This file lists the third-party
components whose code or binaries are distributed in this repository, along
with their licenses and attribution.

The on-device model files are **not** distributed in this repository; see
[`Models/README.md`](Models/README.md) for their sources and licenses.

## Bundled binaries

The prebuilt frameworks in `Frameworks/` are compiled from the projects below
and redistributed under the MIT License.

### llama.cpp

- **Project:** llama.cpp — <https://github.com/ggml-org/llama.cpp>
- **Source revision used:** `f9f33654a63d6a39bf6059b4f96c125ded827728`
- **Distributed as:** `Frameworks/llama.xcframework` (includes `ggml` components)
- **License:** MIT

### whisper.cpp

- **Project:** whisper.cpp — <https://github.com/ggml-org/whisper.cpp>
- **Source revision used:** `fc674574ca27cac59a15e5b22a09b9d9ad62aafe`
- **Distributed as:** `Frameworks/whisper.xcframework` (includes `ggml` components)
- **License:** MIT

### MIT License

The following license applies to both projects above:

```
MIT License

Copyright (c) 2023-2026 The ggml authors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Swift Package dependencies

Resolved at build time from their own repositories and not vendored here:

- [Firebase iOS SDK](https://github.com/firebase/firebase-ios-sdk) — Apache-2.0
- [GRDB.swift](https://github.com/groue/GRDB.swift) — MIT
- [RevenueCat purchases-ios-spm](https://github.com/RevenueCat/purchases-ios-spm) — MIT

## Bundled assets

### Manrope font

- **Project:** Manrope — <https://github.com/sharanda/manrope>
- **Copyright:** Copyright 2019 The Manrope Project Authors (<https://github.com/sharanda/manrope>)
- **Distributed as:** `Neuroline/Fonts/Manrope-*.ttf`
- **License:** SIL Open Font License 1.1 (OFL-1.1) — <https://openfontlicense.org>

### Instrument Serif font

- **Project:** Instrument Serif — <https://github.com/Instrument/instrument-serif>
- **Copyright:** Copyright 2022 The Instrument Serif Project Authors (<https://github.com/Instrument/instrument-serif>)
- **Distributed as:** `Neuroline/Fonts/InstrumentSerif-*.ttf`
- **License:** SIL Open Font License 1.1 (OFL-1.1) — <https://openfontlicense.org>

## Models

Downloaded separately (not part of this repository):

- Whisper `ggml-base.en.bin` — MIT (ggerganov/whisper.cpp)
- BGE small en v1.5 (`bge-small-en-v1.5-q8_0.gguf`) — MIT (BAAI/bge-small-en-v1.5)
- SmolLM2-360M-Instruct (`SmolLM2-360M-Instruct-Q4_K_M.gguf`) — Apache-2.0 (Hugging Face SmolLM2)

See [`Models/README.md`](Models/README.md) for exact sources.
