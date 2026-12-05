import 'package:hive_flutter/hive_flutter.dart';
import '../../core/constants.dart';

class HistoryEntry {
  final String id;
  final String original;
  final String polished;
  final String command;
  final DateTime timestamp;

  HistoryEntry({
    required this.id,
    required this.original,
    required this.polished,
    required this.command,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'original': original,
        'polished': polished,
        'command': command,
        'timestamp': timestamp.toIso8601String(),
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) {
    return HistoryEntry(
      id: json['id'] as String,
      original: json['original'] as String,
      polished: json['polished'] as String,
      command: json['command'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }
}

class HistoryService {
  static final HistoryService _instance = HistoryService._internal();
  factory HistoryService() => _instance;
  HistoryService._internal();

  Box? _box;

  Future<void> init() async {
    _box = await Hive.openBox(ApiConstants.historyBoxName);
  }

  Future<void> save(HistoryEntry entry) async {
    if (_box == null) await init();

    if (_box!.length >= ApiConstants.maxHistoryItems) {
      final oldestKey = _box!.keys.first;
      await _box!.delete(oldestKey);
    }

    await _box!.put(entry.id, entry.toJson());
  }

  List<HistoryEntry> getAll() {
    if (_box == null) return [];

    final entries = _box!.values
        .map((e) => HistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return entries;
  }

  Future<void> delete(String id) async {
    if (_box == null) return;
    await _box!.delete(id);
  }

  Future<void> clearAll() async {
    if (_box == null) return;
    await _box!.clear();
  }

  int get count => _box?.length ?? 0;
}
