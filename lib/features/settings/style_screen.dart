import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import 'style_provider.dart';

class StyleScreen extends ConsumerWidget {
  const StyleScreen({super.key});

  static const _styles = [
    _StyleOption(
      value: 'neutral',
      title: 'Neutral',
      subtitle: 'Clean up filler words, keep original tone',
      icon: Icons.balance_outlined,
    ),
    _StyleOption(
      value: 'professional',
      title: 'Professional',
      subtitle: 'Formal business tone for emails and docs',
      icon: Icons.work_outline,
    ),
    _StyleOption(
      value: 'casual',
      title: 'Casual',
      subtitle: 'Friendly, conversational tone',
      icon: Icons.emoji_people_outlined,
    ),
    _StyleOption(
      value: 'technical',
      title: 'Technical',
      subtitle: 'Precise language for coding and docs',
      icon: Icons.code_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentStyle = ref.watch(styleProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Default Style',
          style: headlineMedium.copyWith(fontSize: 24),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _styles.length,
        itemBuilder: (context, index) {
          final style = _styles[index];
          final isSelected = style.value == currentStyle;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.cardWhite,
              borderRadius: BorderRadius.circular(16),
              border: isSelected
                  ? Border.all(color: AppColors.brandGreen, width: 2)
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  ref.read(styleProvider.notifier).setStyle(style.value);
                },
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.brandGreen.withValues(alpha: 0.1)
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          style.icon,
                          color: isSelected
                              ? AppColors.brandGreen
                              : AppColors.textSecondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              style.title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? AppColors.brandGreen
                                    : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              style.subtitle,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        const Icon(
                          Icons.check_circle,
                          color: AppColors.brandGreen,
                          size: 24,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StyleOption {
  final String value;
  final String title;
  final String subtitle;
  final IconData icon;

  const _StyleOption({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}
