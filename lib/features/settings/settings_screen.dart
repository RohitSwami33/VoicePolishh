import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/mic_permission.dart';
import '../../core/theme.dart';
import '../dictation/dictation_screen.dart';
import '../history/history_provider.dart';
import 'theme_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  bool _bubbleActive = false;
  bool _accessibility = false;
  bool _overlayBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshBubbleState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshBubbleState();
    }
  }

  Future<void> _refreshBubbleState() async {
    try {
      final state = await androidDictation.invokeMapMethod<String, bool>(
        'overlayStatus',
      );
      if (mounted) {
        setState(() {
          _bubbleActive = state?['mic'] ?? false;
          _accessibility = state?['accessibility'] ?? false;
        });
      }
    } catch (_) {
      // The native overlay is available on Android only.
    }
  }

  @override
  Widget build(BuildContext context) {
    final historyCount = ref.watch(historyProvider).length;
    final isDark = ref.watch(themeProvider);
    final colors = isDark ? AppColorsTheme.dark : AppColorsTheme.light;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(
          'Settings',
          style: headlineMedium.copyWith(
            fontSize: 24,
            color: colors.textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _SectionTitle(title: 'Appearance', colors: colors),
          _SettingsTile(
            icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            title: 'Dark Mode',
            subtitle: isDark ? 'On' : 'Off',
            trailing: Switch(
              value: isDark,
              onChanged: (_) => ref.read(themeProvider.notifier).toggle(),
              activeThumbColor: AppColors.brandGreen,
            ),
            colors: colors,
          ),
          const SizedBox(height: 16),
          _SectionTitle(title: 'Overlay', colors: colors),
          _SettingsTile(
            icon: Icons.bubble_chart_outlined,
            title: 'Floating microphone',
            subtitle: _accessibility
                ? 'Appears when the keyboard is open'
                : 'Requires the VoicePolish accessibility service',
            trailing: Switch(
              value: _bubbleActive,
              onChanged: _overlayBusy ? null : _onBubbleSwitchChanged,
              activeThumbColor: AppColors.brandGreen,
            ),
            colors: colors,
          ),
          if (_bubbleActive && !_accessibility)
            TextButton(
              onPressed: () =>
                  androidDictation.invokeMethod<void>('openAccessibility'),
              child: const Text('Open Android Accessibility'),
            ),
          const SizedBox(height: 16),
          _SectionTitle(title: 'Dictation', colors: colors),
          _SettingsTile(
            icon: Icons.graphic_eq,
            title: 'Speech recognition',
            subtitle: 'Choose an offline voice model or Groq',
            onTap: () => context.push('/models'),
            colors: colors,
          ),
          _SettingsTile(
            icon: Icons.auto_fix_high,
            title: 'Text polishing',
            subtitle: 'Connect an optional API key',
            onTap: () => context.push('/polishing'),
            colors: colors,
          ),
          _SettingsTile(
            icon: Icons.history,
            title: 'History',
            subtitle: '$historyCount dictations saved',
            onTap: () => _confirmClearHistory(context, ref),
            colors: colors,
          ),
          _SettingsTile(
            icon: Icons.menu_book_outlined,
            title: 'Custom Dictionary',
            subtitle: 'Preferred spellings for text polishing',
            onTap: () => context.push('/dictionary'),
            colors: colors,
          ),
          _SettingsTile(
            icon: Icons.palette_outlined,
            title: 'Default Style',
            subtitle: 'Used when text polishing is enabled',
            onTap: () => context.push('/style'),
            colors: colors,
          ),
          const SizedBox(height: 16),
          _SectionTitle(title: 'About', colors: colors),
          _SettingsTile(
            icon: Icons.info_outline,
            title: 'Version',
            subtitle: '1.1.0',
            enabled: false,
            colors: colors,
          ),
          _SettingsTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy Policy',
            subtitle: 'How we handle your data',
            onTap: () => context.push('/privacy'),
            colors: colors,
          ),
          const SizedBox(height: 32),
          Center(
            child: Text(
              'VoicePolish — AI Voice Dictation',
              style: TextStyle(fontSize: 13, color: colors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onBubbleSwitchChanged(bool enable) async {
    if (_overlayBusy) return;
    setState(() => _overlayBusy = true);

    try {
      if (enable && !await MicPermission.ensureGranted()) {
        if (mounted) {
          _showOverlayMessage(
            'Allow microphone access to use the floating mic.',
          );
        }
        return;
      }
      await androidDictation.invokeMethod<void>('setFloatingMic', enable);
      await _refreshBubbleState();
      if (enable && !_accessibility) {
        if (mounted) {
          _showOverlayMessage('Enable VoicePolish in Android Accessibility.');
        }
        await androidDictation.invokeMethod<void>('openAccessibility');
      }
    } catch (_) {
      if (mounted) {
        _showOverlayMessage(
          'Could not change the floating microphone setting.',
        );
      }
    } finally {
      if (mounted) setState(() => _overlayBusy = false);
    }
  }

  void _showOverlayMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _confirmClearHistory(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('This will delete all saved dictations.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              ref.read(historyProvider.notifier).clearAll();
              Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('History cleared'),
                    backgroundColor: AppColors.brandGreen,
                  ),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.colors});

  final String title;
  final AppColorsTheme colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          color: colors.textMuted,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
    this.enabled = true,
    required this.colors,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool enabled;
  final AppColorsTheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 22, color: AppColors.brandGreen),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          color: enabled
                              ? colors.textPrimary
                              : colors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null)
                  trailing!
                else if (enabled && onTap != null)
                  Icon(Icons.chevron_right, color: colors.textMuted, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
