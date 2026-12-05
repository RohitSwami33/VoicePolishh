import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voicepolish/main.dart';

void main() {
  testWidgets('Home opens the offline model chooser without an API key', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: VoicePolishApp()));
    await tester.pumpAndSettle();

    expect(find.text('Start recording'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Speech recognition'));
    await tester.pumpAndSettle();
    expect(find.text('NVIDIA Parakeet v3'), findsOneWidget);
    expect(find.text('Qwen3-ASR 0.6B'), findsOneWidget);
  });
}
