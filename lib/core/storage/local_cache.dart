import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence layer backed by `shared_preferences`.
///
/// Stores JWT token, preferred language (`EN | AM | AO`), user profile,
/// cached trips, cached tickets, and last-synced timestamps for offline reads.
class LocalCache {
  static const String _kToken = 'safar_auth_token';
  static const String _kLang = 'safar_preferred_lang';
  static const String _kUser = 'safar_user_json';
  static const String _kTrips = 'safar_cached_trips_json';
  static const String _kTripsSyncedAt = 'safar_cached_trips_synced_at';
  static const String _kTickets = 'safar_cached_tickets_json';
  static const String _kTicketsSyncedAt = 'safar_cached_tickets_synced_at';
  static const String _kRememberPhone = 'safar_remember_phone';

  final SharedPreferences _prefs;

  LocalCache(this._prefs);

  static Future<LocalCache> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalCache(prefs);
  }

  // Auth token
  String? getToken() => _prefs.getString(_kToken);

  Future<void> setToken(String token) async {
    await _prefs.setString(_kToken, token);
  }

  Future<void> clearToken() async {
    await _prefs.remove(_kToken);
  }

  // Remembered phone
  String? getRememberedPhone() => _prefs.getString(_kRememberPhone);

  Future<void> setRememberedPhone(String? phone) async {
    if (phone == null || phone.isEmpty) {
      await _prefs.remove(_kRememberPhone);
    } else {
      await _prefs.setString(_kRememberPhone, phone);
    }
  }

  // Language preference (`EN` | `AM` | `AO`)
  String getPreferredLang() => _prefs.getString(_kLang) ?? 'EN';

  Future<void> setPreferredLang(String code) async {
    await _prefs.setString(_kLang, code.toUpperCase());
  }

  // User JSON
  Map<String, dynamic>? getUserJson() => _getJsonMap(_kUser);

  Future<void> setUserJson(Map<String, dynamic> json) async {
    await _prefs.setString(_kUser, jsonEncode(json));
  }

  Future<void> clearUser() async {
    await _prefs.remove(_kUser);
  }

  // Cached Trips
  List<Map<String, dynamic>> getCachedTrips() => _getJsonList(_kTrips);

  DateTime? getTripsSyncedAt() => _getDateTime(_kTripsSyncedAt);

  Future<void> setCachedTrips(List<Map<String, dynamic>> trips) async {
    await _prefs.setString(_kTrips, jsonEncode(trips));
    await _prefs.setString(_kTripsSyncedAt, DateTime.now().toIso8601String());
  }

  // Cached Tickets
  List<Map<String, dynamic>> getCachedTickets() => _getJsonList(_kTickets);

  DateTime? getTicketsSyncedAt() => _getDateTime(_kTicketsSyncedAt);

  Future<void> setCachedTickets(List<Map<String, dynamic>> tickets) async {
    await _prefs.setString(_kTickets, jsonEncode(tickets));
    await _prefs.setString(_kTicketsSyncedAt, DateTime.now().toIso8601String());
  }

  // Session clear (keeps preferred language & remembered phone)
  Future<void> clearSession() async {
    await clearToken();
    await clearUser();
  }

  Map<String, dynamic>? _getJsonMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _getJsonList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
      // Ignore malformed cache entries.
    }
    return const [];
  }

  DateTime? _getDateTime(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
