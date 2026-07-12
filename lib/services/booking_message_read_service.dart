import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class BookingMessageReadService {
  const BookingMessageReadService();

  Future<Map<String, DateTime>> load({
    required bool adminMode,
    required String ownerId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(adminMode: adminMode, ownerId: ownerId));
    if (raw == null || raw.isEmpty) return {};

    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return {};
    }
    if (decoded is! Map<String, dynamic>) return {};

    final markers = <String, DateTime>{};
    for (final entry in decoded.entries) {
      final readAt = DateTime.tryParse(entry.value.toString());
      if (readAt != null) markers[entry.key] = readAt;
    }
    return markers;
  }

  Future<void> save({
    required bool adminMode,
    required String ownerId,
    required Map<String, DateTime> markers,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(
      markers.map((key, value) => MapEntry(key, value.toIso8601String())),
    );
    await prefs.setString(
      _key(adminMode: adminMode, ownerId: ownerId),
      encoded,
    );
  }

  String _key({required bool adminMode, required String ownerId}) {
    return 'booking_message_read_markers_${adminMode ? 'admin' : 'client'}_$ownerId';
  }
}
