import 'package:flutter/material.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Recording and transcription', style: title),
          const Text(
            'VoicePolish records when you start dictation. On-device models transcribe audio locally. If you select Groq speech recognition, VoicePolish sends audio to Groq using your API key. Temporary recordings are deleted after processing. Model downloads come from Hugging Face.',
          ),
          const SizedBox(height: 20),
          Text('Optional text polishing', style: title),
          const Text(
            'When you enable polishing and save a key, VoicePolish sends the transcript, polishing prompt, writing style, and custom dictionary to the API endpoint you choose. Your key is stored in device secure storage and sent to that endpoint for authentication.',
          ),
          const SizedBox(height: 20),
          Text('Floating microphone and history', style: title),
          const Text(
            'The Android accessibility service detects a focused editable field and keyboard so you can dictate into other apps. The service skips password fields. If insertion fails, the transcript is copied to your clipboard. In-app recordings appear in your local History, which you can clear in Settings.',
          ),
        ],
      ),
    );
  }
}
