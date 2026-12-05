import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/router.dart';
import 'core/theme.dart';
import 'features/dictation/dictation_screen.dart';
import 'features/settings/theme_provider.dart';
import 'shared/services/history_service.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  if (binding.platformDispatcher.defaultRouteName == '/dictate') {
    runApp(const ProviderScope(child: _OverlayApp()));
    return;
  }
  await Hive.initFlutter();
  await HistoryService().init();
  runApp(const ProviderScope(child: VoicePolishApp()));
}

class _OverlayApp extends ConsumerWidget {
  const _OverlayApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'VoicePolish',
      initialRoute: '/',
      debugShowCheckedModeBanner: false,
      theme: ref.watch(themeProvider) ? AppTheme.dark : AppTheme.light,
      home: const DictationScreen(overlay: true),
    );
  }
}

class VoicePolishApp extends ConsumerWidget {
  const VoicePolishApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'VoicePolish',
      debugShowCheckedModeBanner: false,
      theme: ref.watch(themeProvider) ? AppTheme.dark : AppTheme.light,
      routerConfig: ref.watch(goRouterProvider),
    );
  }
}
