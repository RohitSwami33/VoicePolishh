import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/services/history_service.dart';

final historyServiceProvider = Provider((ref) => HistoryService());

final historyProvider = StateNotifierProvider<HistoryNotifier, List<HistoryEntry>>((ref) {
  return HistoryNotifier(ref.read(historyServiceProvider));
});

class HistoryNotifier extends StateNotifier<List<HistoryEntry>> {
  final HistoryService _service;

  HistoryNotifier(this._service) : super([]) {
    _load();
  }

  void _load() {
    state = _service.getAll();
  }

  Future<void> addEntry(HistoryEntry entry) async {
    await _service.save(entry);
    state = _service.getAll();
  }

  Future<void> deleteEntry(String id) async {
    await _service.delete(id);
    state = _service.getAll();
  }

  Future<void> clearAll() async {
    await _service.clearAll();
    state = [];
  }
}
