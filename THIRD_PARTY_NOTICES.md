# Third-party notices

Pip is MIT-licensed (see [LICENSE](LICENSE)) and builds on these projects:

| Project | Used for | Licence |
|---|---|---|
| [farzaa/clicky](https://github.com/farzaa/clicky) | The original app Pip is forked from | MIT, Copyright (c) Farza Majeed |
| [Sparkle](https://github.com/sparkle-project/Sparkle) | App updates | MIT |
| [FluidAudio](https://github.com/FluidInference/FluidAudio) (FluidInference) | Runs the Kokoro voice on this Mac (Core ML) | Apache-2.0 |
| [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) (hexgrad), Core ML conversion [FluidInference/kokoro-82m-coreml](https://huggingface.co/FluidInference/kokoro-82m-coreml) | The on-device voice model, downloaded on request from Settings › Voice | Apache-2.0 |
| [WhisperKit](https://github.com/argmaxinc/WhisperKit) (Argmax) | Speech recognition on this Mac (Core ML) | MIT, Copyright (c) 2024 argmax, inc. |
| [swift-argument-parser](https://github.com/apple/swift-argument-parser) (Apple, pulled in by WhisperKit) | Build dependency of WhisperKit | Apache-2.0 |
| [Whisper](https://github.com/openai/whisper) (OpenAI), Core ML conversion [argmaxinc/whisperkit-coreml](https://huggingface.co/argmaxinc/whisperkit-coreml) | The speech-recognition models (base, small), downloaded on request from Settings › Voice or on first use | MIT |

FluidAudio ships its own third-party notices (Misaki lexicon, G2P models, NeMo text processing and others) in its [ThirdPartyLicenses](https://github.com/FluidInference/FluidAudio/tree/main/ThirdPartyLicenses) folder; they apply to the parts of FluidAudio that Pip uses.

The Kokoro model files are not part of this repository or the app download. Pip fetches them from Hugging Face only when you click **Download** in Settings › Voice.

The Whisper models are not part of this repository or the app download either. Pip fetches them from Hugging Face when you click **Download** under Settings › Voice › Speech recognition, or the first time you talk with "On this Mac" selected.
