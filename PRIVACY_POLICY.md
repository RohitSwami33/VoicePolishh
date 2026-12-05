# VoicePolish privacy

## Recording and recognition

VoicePolish records audio after you tap the in-app or floating microphone. With Parakeet or Qwen selected, recognition runs on your device. The app downloads the selected model from Hugging Face during installation.

If you select Groq for speech recognition, VoicePolish sends each recording to Groq using your API key. Groq's data handling terms apply. VoicePolish deletes its temporary audio file after processing.

## Optional text polishing

When you enable polishing, VoicePolish sends the transcript, polishing prompt, writing style, and custom dictionary to the API endpoint you configure. Your provider's terms apply to this data. The app stores your API key in device secure storage and sends it to the selected provider to authenticate requests. You can disable polishing or remove the key in Settings.

## Floating microphone and local data

The optional Android accessibility service detects when an editable field and its keyboard are open. It inserts the transcript into the field you chose, or copies it to Android's clipboard if insertion is unavailable. VoicePolish skips password fields.

In-app dictations are saved in local history on your device. You can clear history, remove dictionary entries or API keys, and turn off the floating mic in Settings. Android's app settings can clear all VoicePolish data.

## Permissions

| Android capability | Purpose |
| --- | --- |
| Microphone | Record speech when you start dictation |
| Accessibility service | Detect the keyboard and insert dictated text into the selected field |
| Internet | Download models, use Groq recognition, or send text to your configured polishing endpoint |
| Vibration | Android feedback |

For privacy questions, use [GitHub Issues](https://github.com/RohitSwami33/VoicePolishh/issues). Keep transcripts and API keys out of public reports.
