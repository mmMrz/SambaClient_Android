import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

/// Saved shares live in Android Keystore-backed storage, so passwords are not
/// world-readable inside the app sandbox the way a plain JSON file would be.
class ConnectionStore {
  ConnectionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'samba_connections_v1';
  final FlutterSecureStorage _storage;

  Future<List<SavedConnection>> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return <SavedConnection>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <SavedConnection>[];
      final items = decoded
          .map(SavedConnection.fromJson)
          .whereType<SavedConnection>()
          .toList()
        ..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
      return items;
    } catch (_) {
      // A corrupted or unreadable keystore entry must not block the app.
      return <SavedConnection>[];
    }
  }

  Future<List<SavedConnection>> upsert(SavedConnection connection) async {
    // Copy before mutating: load() may hand back a fixed-length or unmodifiable
    // list, and callers must never be able to corrupt the stored collection.
    final items = <SavedConnection>[...await load()];
    items.removeWhere(
      (item) => item.host == connection.host && item.share == connection.share,
    );
    items.insert(0, connection);
    await _write(items);
    return items;
  }

  Future<List<SavedConnection>> remove(SavedConnection connection) async {
    final items = <SavedConnection>[...await load()];
    items.removeWhere(
      (item) => item.host == connection.host && item.share == connection.share,
    );
    await _write(items);
    return items;
  }

  Future<void> _write(List<SavedConnection> items) {
    return _storage.write(
      key: _key,
      value: jsonEncode(items.map((item) => item.toJson()).toList()),
    );
  }
}
