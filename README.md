# VoicePolish

VoicePolish is a Flutter app for Android dictation. Choose on-device speech recognition or use your own Groq key. Text polishing is optional and works with OpenAI-compatible and Anthropic-compatible endpoints.

## Set up dictation

1. Open **Speech recognition** and download **NVIDIA Parakeet v3** (671 MB, English and 24 other European languages) or **Qwen3-ASR 0.6B** (987 MB, multilingual including Hindi and English).
2. Tap **Start recording**, allow microphone access, and speak. Tap **Stop recording** to get a selectable transcript. Use **Copy text** to paste it anywhere.
3. To dictate into other apps, turn on **Settings → Floating microphone** and enable VoicePolish in Android Accessibility. The mic appears beside the keyboard when a supported editable field is focused. VoicePolish inserts the transcript at the cursor when available or copies it to the clipboard if insertion fails.

If Android restricts the accessibility service after sideloading, open Android Settings → Apps → VoicePolish and check **Allow restricted settings** in the overflow menu. [Android Help](https://support.google.com/android/answer/12623953)

Recordings can run for up to 30 seconds per clip. Models are downloaded separately and checked against pinned SHA-256 hashes. A downloaded model can run offline.

## Use Groq for speech recognition

Go to **Settings → Speech recognition → Groq API**, choose Whisper Large v3 Turbo or Whisper Large v3, enter your Groq key, and tap **Save and use Groq**. VoicePolish sends each recording to Groq while this source is active. Select an installed model to go back to on-device recognition, or remove the Groq key from its settings. [Groq speech-to-text documentation](https://console.groq.com/docs/speech-to-text)

## Enable text polishing

Go to **Settings → Text polishing**. Choose **OpenAI-compatible** for Chat Completions or **Anthropic-compatible** for Messages, set the API base URL and model ID, enter your API key, and enable automatic polishing. Use HTTPS for your provider or gateway. HTTP is supported for literal IPv4 addresses in the Tailscale range when connected to your trusted tailnet. The key is stored using device secure storage. Edit **Polishing prompt** to guide how the provider cleans up transcripts. **Test connection** uses a built-in sample and leaves the settings unsaved.

Text polishing is configured independently of speech recognition. When polishing is enabled, the transcript, polishing prompt, writing style, and custom dictionary go to the configured provider. Without a polishing key, with polishing disabled, or if a polishing request fails, the app returns the unmodified transcript.

## Build for Android

[GitHub Releases](https://github.com/RohitSwami33/VoicePolishh/releases) lists published packages when available. The steps below build the current source.

Use Flutter with Dart 3.12+, Java 17, and Android NDK 29.0.14206865. The Android app supports Android 7.0 (API 24) or newer.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

The repository's release build uses the debug signing key for sideload testing. Use your distribution signing key for a public release.

## License and privacy

The app source is under the [MIT License](LICENSE). Speech model files are downloaded separately from their upstream repositories and use their own model licenses. [Parakeet v3](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3) · [Qwen3-ASR 0.6B](https://huggingface.co/Qwen/Qwen3-ASR-0.6B) · [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)

See [VoicePolish privacy](PRIVACY_POLICY.md) for what stays on your device and what is sent to an optional provider.
