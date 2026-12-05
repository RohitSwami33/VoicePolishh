import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants.dart';

final dictionaryProvider =
    StateNotifierProvider<DictionaryNotifier, List<String>>((ref) {
  return DictionaryNotifier();
});

class DictionaryNotifier extends StateNotifier<List<String>> {
  DictionaryNotifier() : super([]) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final words = prefs.getStringList(ApiConstants.dictionaryKey) ?? [];
    state = words;
  }

  Future<void> addWord(String word) async {
    if (state.contains(word.toLowerCase())) return;
    final updated = [...state, word.toLowerCase()];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ApiConstants.dictionaryKey, updated);
    state = updated;
  }

  Future<void> removeWord(String word) async {
    final updated = state.where((w) => w != word.toLowerCase()).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ApiConstants.dictionaryKey, updated);
    state = updated;
  }
}
