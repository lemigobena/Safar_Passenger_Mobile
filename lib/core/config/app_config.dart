import 'package:flutter/foundation.dart';

/// Environment and runtime configuration for Safar Passenger Mobile.
///
/// Override at build/run time with:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000`
class AppConfig {
  const AppConfig._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Base URL without trailing slash.
  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/')
          ? _envBaseUrl.substring(0, _envBaseUrl.length - 1)
          : _envBaseUrl;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://127.0.0.1:3000';
  }

  static const Duration requestTimeout = Duration(seconds: 12);
  static const List<Duration> getRetryDelays = [
    Duration(milliseconds: 500),
    Duration(seconds: 1),
    Duration(seconds: 2),
  ];

  static const Duration seatHoldDuration = Duration(minutes: 10);
  static const Duration seatHoldWarningThreshold = Duration(minutes: 2);
  static const Duration loginLockoutDuration = Duration(minutes: 15);
  static const int maxLoginAttempts = 5;
  static const String ussdCode = '*842#';
}
