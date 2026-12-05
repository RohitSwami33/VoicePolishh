import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants.dart';

final styleProvider =
    StateNotifierProvider<StyleNotifier, String>((ref) {
  return StyleNotifier();
});

class StyleNotifier extends StateNotifier<String> {
  StyleNotifier() : super('neutral') {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString(ApiConstants.defaultStyleKey) ?? 'neutral';
  }

  Future<void> setStyle(String style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ApiConstants.defaultStyleKey, style);
    state = style;
  }
}
