import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/dictation/dictation_screen.dart';
import '../features/history/history_screen.dart';
import '../features/groq/groq_settings_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/dictionary_screen.dart';
import '../features/settings/style_screen.dart';
import '../features/settings/privacy_screen.dart';
import '../features/models/models_screen.dart';
import '../features/polish/polish_settings_screen.dart';
import '../features/settings/theme_provider.dart';
import 'theme.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final goRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => _AppShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DictationScreen(),
          ),
          GoRoute(
            path: '/history',
            builder: (context, state) => const HistoryScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/models',
        builder: (context, state) => const ModelsScreen(),
      ),
      GoRoute(
        path: '/groq',
        builder: (context, state) => const GroqSettingsScreen(),
      ),
      GoRoute(
        path: '/polishing',
        builder: (context, state) => const PolishSettingsScreen(),
      ),
      GoRoute(
        path: '/dictionary',
        builder: (context, state) => const DictionaryScreen(),
      ),
      GoRoute(path: '/style', builder: (context, state) => const StyleScreen()),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const PrivacyScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _AppShell extends ConsumerWidget {
  final Widget child;

  const _AppShell({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(themeProvider);
    final colors = isDark ? AppColorsTheme.dark : AppColorsTheme.light;

    return Scaffold(
      backgroundColor: colors.background,
      body: child,
      bottomNavigationBar: NavigationBar(
        backgroundColor: colors.background,
        indicatorColor: Colors.transparent,
        selectedIndex: _currentIndex(context),
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              context.go('/');
            case 1:
              context.go('/history');
            case 2:
              context.go('/settings');
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.book_outlined),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    switch (location) {
      case '/history':
        return 1;
      case '/settings':
        return 2;
      default:
        return 0;
    }
  }
}
