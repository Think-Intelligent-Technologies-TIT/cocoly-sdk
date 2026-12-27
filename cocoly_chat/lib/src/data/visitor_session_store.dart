import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores the opaque tokens needed to resume this device's visitor chats.
abstract class CocolyVisitorSessionStore {
  Future<List<String>> read(String key);
  Future<void> write(String key, List<String> tokens);
}

class CocolySecureVisitorSessionStore implements CocolyVisitorSessionStore {
  const CocolySecureVisitorSessionStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<List<String>> read(String key) async {
    final value = await _storage.read(key: key);
    if (value == null) return const [];
    try {
      return (jsonDecode(value) as List<dynamic>)
          .whereType<String>()
          .where((token) => token.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> write(String key, List<String> tokens) async {
    if (tokens.isEmpty) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(key: key, value: jsonEncode(tokens));
    }
  }
}
