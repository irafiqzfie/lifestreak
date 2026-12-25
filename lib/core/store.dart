import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small key-value storage on the device.
abstract class Store {
  Iterable<String> get keys;
  Object? read(String key);
  Future<void> write(String key, Object value);
  Future<void> remove(String key);

  /// False when nothing can be kept after the app closes.
  bool get isPermanent;

  static Future<Store> open() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const probe = 'storage_check';
      if (!await prefs.setBool(probe, true)) return MemoryStore();
      await prefs.remove(probe);
      return PrefsStore(prefs);
    } catch (error) {
      // Private browsing and some embedded browsers refuse storage.
      debugPrint('Storage is unavailable: $error');
      return MemoryStore();
    }
  }
}

class PrefsStore implements Store {
  PrefsStore(this._prefs);
  final SharedPreferences _prefs;

  @override
  bool get isPermanent => true;
  @override
  Iterable<String> get keys => _prefs.getKeys();
  @override
  Object? read(String key) => _prefs.get(key);

  @override
  Future<void> write(String key, Object value) async {
    switch (value) {
      case bool v:
        await _prefs.setBool(key, v);
      case String v:
        await _prefs.setString(key, v);
      default:
        throw ArgumentError.value(value, 'value', 'Unsupported type');
    }
  }

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

class MemoryStore implements Store {
  MemoryStore([Map<String, Object>? initial]) : _data = {...?initial};
  final Map<String, Object> _data;

  @override
  bool get isPermanent => false;
  @override
  Iterable<String> get keys => _data.keys.toList();
  @override
  Object? read(String key) => _data[key];
  @override
  Future<void> write(String key, Object value) async => _data[key] = value;
  @override
  Future<void> remove(String key) async => _data.remove(key);
}

/// Replaced in main() with the opened store.
final storeProvider = Provider<Store>((ref) => MemoryStore());
