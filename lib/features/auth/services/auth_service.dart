import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../../../shared/models/user_model.dart';

/// Auth session payload returned by login/register.
class AuthSession {
  final String token;
  final UserModel user;

  const AuthSession({required this.token, required this.user});
}

/// Auth & profile API service wired to `Safar_Backend`.
class AuthService {
  final ApiClient apiClient;
  final LocalCache? cache;

  const AuthService({
    required this.apiClient,
    this.cache,
  });

  /// Normalizes Ethiopian phone input to E.164 (`+2519XXXXXXXX` or `+2517XXXXXXXX`).
  /// Accepts local formats entered after the `+251` prefix (`911 234 567`, `711234567`)
  /// as well as `09...`, `07...`, `251...`, and `+251...`.
  static String normalizeEthiopianPhone(String input) {
    final cleaned = input.replaceAll(RegExp(r'[\s()\-]'), '');
    if (RegExp(r'^\+251[79]\d{8}$').hasMatch(cleaned)) return cleaned;
    if (RegExp(r'^251[79]\d{8}$').hasMatch(cleaned)) return '+$cleaned';
    if (RegExp(r'^0[79]\d{8}$').hasMatch(cleaned)) return '+251${cleaned.substring(1)}';
    if (RegExp(r'^[79]\d{8}$').hasMatch(cleaned)) return '+251$cleaned';
    return cleaned;
  }

  static bool isValidEthiopianPhone(String input) {
    final normalized = normalizeEthiopianPhone(input);
    return RegExp(r'^\+251[79]\d{8}$').hasMatch(normalized);
  }

  /// Strips leading `+251` / `0` for displaying inside the `+251 | _____` input.
  static String toLocalDigits(String? phone) {
    if (phone == null || phone.isEmpty) return '';
    final normalized = normalizeEthiopianPhone(phone);
    if (normalized.startsWith('+251')) return normalized.substring(4);
    return phone;
  }

  Future<AuthSession> login({
    required String phone,
    required String password,
    bool rememberMe = true,
  }) async {
    final normalizedPhone = normalizeEthiopianPhone(phone);
    final data = await apiClient.post(
      '/api/auth/login',
      body: {
        'phone': normalizedPhone,
        'password': password,
        'channel': 'Mobile',
      },
    ) as Map<String, dynamic>;

    final token = (data['token'] ?? '').toString();
    final userJson = Map<String, dynamic>.from(
      (data['user'] ?? data['passenger'] ?? const <String, dynamic>{}) as Map,
    );
    final user = UserModel.fromJson(userJson);

    await cache?.setToken(token);
    await cache?.setUserJson(user.toJson());
    await cache?.setPreferredLang(user.preferredLang);
    await cache?.setRememberedPhone(rememberMe ? normalizedPhone : null);

    return AuthSession(token: token, user: user);
  }

  Future<AuthSession> register({
    required String name,
    required String phone,
    required String password,
    required String preferredLang,
  }) async {
    final normalizedPhone = normalizeEthiopianPhone(phone);
    final data = await apiClient.post(
      '/api/passengers/register',
      body: {
        'name': name.trim(),
        'phone': normalizedPhone,
        'password': password,
        'preferredLang': preferredLang.toUpperCase(),
        'channel': 'Mobile',
      },
    ) as Map<String, dynamic>;

    final token = (data['token'] ?? '').toString();
    final passengerJson = Map<String, dynamic>.from(
      (data['passenger'] ?? data['user'] ?? const <String, dynamic>{}) as Map,
    );
    final user = UserModel.fromJson(passengerJson);

    await cache?.setToken(token);
    await cache?.setUserJson(user.toJson());
    await cache?.setPreferredLang(user.preferredLang);
    await cache?.setRememberedPhone(normalizedPhone);

    return AuthSession(token: token, user: user);
  }

  Future<UserModel> fetchMe() async {
    final data = await apiClient.get('/api/auth/me') as Map<String, dynamic>;
    final userJson = data['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : data;
    final user = UserModel.fromJson(userJson);
    await cache?.setUserJson(user.toJson());
    await cache?.setPreferredLang(user.preferredLang);
    return user;
  }

  Future<UserModel> updateProfile({
    String? name,
    String? preferredLang,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (preferredLang != null) body['preferredLang'] = preferredLang.toUpperCase();

    final data = await apiClient.patch(
      '/api/passengers/profile',
      body: body,
    ) as Map<String, dynamic>;
    final userJson = data['passenger'] is Map
        ? Map<String, dynamic>.from(data['passenger'] as Map)
        : data;
    final user = UserModel.fromJson(userJson);
    await cache?.setUserJson(user.toJson());
    await cache?.setPreferredLang(user.preferredLang);
    return user;
  }

  Future<void> logout() async {
    await cache?.clearSession();
  }

  static Duration defaultLockoutDuration() => AppConfig.loginLockoutDuration;
}
