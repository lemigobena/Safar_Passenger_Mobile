import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_passenger_mobile/core/l10n/app_strings.dart';
import 'package:safar_passenger_mobile/core/l10n/locale_controller.dart';
import 'package:safar_passenger_mobile/core/network/api_client.dart';
import 'package:safar_passenger_mobile/core/storage/local_cache.dart';
import 'package:safar_passenger_mobile/core/theme/app_theme.dart';
import 'package:safar_passenger_mobile/features/auth/screens/login_screen.dart';
import 'package:safar_passenger_mobile/features/auth/screens/register_screen.dart';
import 'package:safar_passenger_mobile/features/auth/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthService phone helpers', () {
    test('normalizes valid Ethiopian phone formats including 9 and 7 prefixes', () {
      expect(AuthService.normalizeEthiopianPhone('911 234 567'), '+251911234567');
      expect(AuthService.normalizeEthiopianPhone('0911234567'), '+251911234567');
      expect(AuthService.normalizeEthiopianPhone('+251911234567'), '+251911234567');
      expect(AuthService.normalizeEthiopianPhone('251711223344'), '+251711223344');
      expect(AuthService.normalizeEthiopianPhone('0711-22-33-44'), '+251711223344');
      expect(AuthService.isValidEthiopianPhone('911234567'), isTrue);
      expect(AuthService.isValidEthiopianPhone('12345'), isFalse);
      expect(AuthService.toLocalDigits('+251911234567'), '911234567');
    });
  });

  group('ApiClient & AuthService contract', () {
    test('maps 403 ACCOUNT_LOCKED with nested lockedUntil into LockoutException', () async {
      final lockedUntil = DateTime.now().add(const Duration(minutes: 15));
      final mockClient = MockClient((req) async {
        expect(req.url.path, '/api/auth/login');
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {
              'code': 'ACCOUNT_LOCKED',
              'message': 'Account temporarily locked due to too many failed attempts',
              'details': {
                'lockedUntil': lockedUntil.toIso8601String(),
              },
            },
          }),
          403,
        );
      });

      final api = ApiClient(baseUrl: 'http://test.local', client: mockClient);
      final service = AuthService(apiClient: api);

      expect(
        () => service.login(phone: '911234567', password: 'wrong'),
        throwsA(
          isA<LockoutException>()
              .having((e) => e.code, 'code', 'ACCOUNT_LOCKED')
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.retryAfter, 'retryAfter', isNotNull),
        ),
      );
    });

    test('login persists token and user, register reads data.passenger', () async {
      SharedPreferences.setMockInitialValues({});
      final cache = await LocalCache.create();
      final mockClient = MockClient((req) async {
        if (req.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'token': 'jwt-login',
                'role': 'PASSENGER',
                'user': {
                  'id': 'u1',
                  'name': 'Abebe Kebede',
                  'phone': '+251911234567',
                  'preferredLang': 'AM',
                },
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'jwt-reg',
              'role': 'PASSENGER',
              'passenger': {
                'id': 'u2',
                'name': 'Sara Bekele',
                'phone': '+251711223344',
                'preferredLang': 'AO',
              },
            },
          }),
          201,
        );
      });

      final api = ApiClient(baseUrl: 'http://test.local', client: mockClient);
      final service = AuthService(apiClient: api, cache: cache);

      final loginSession = await service.login(
        phone: '911 234 567',
        password: 'Password123',
      );
      expect(loginSession.token, 'jwt-login');
      expect(loginSession.user.name, 'Abebe Kebede');
      expect(cache.getToken(), 'jwt-login');
      expect(cache.getPreferredLang(), 'AM');

      final regSession = await service.register(
        name: 'Sara Bekele',
        phone: '0711223344',
        password: 'Password123',
        preferredLang: 'AO',
      );
      expect(regSession.token, 'jwt-reg');
      expect(regSession.user.name, 'Sara Bekele');
      expect(cache.getToken(), 'jwt-reg');
    });

    test('retries safe GET requests on SocketException but never blind-retries POST', () async {
      var getAttempts = 0;
      var postAttempts = 0;
      final recordedDelays = <Duration>[];

      final mockClient = MockClient((req) async {
        if (req.method == 'GET') {
          getAttempts += 1;
          if (getAttempts < 3) {
            throw const SocketException('network down');
          }
          return http.Response(jsonEncode({'success': true, 'data': {'ok': true}}), 200);
        }
        postAttempts += 1;
        throw const SocketException('network down');
      });

      final api = ApiClient(
        baseUrl: 'http://test.local',
        client: mockClient,
        delayFn: (d) async => recordedDelays.add(d),
      );

      final res = await api.get('/api/passengers/trips');
      expect(res, {'ok': true});
      expect(getAttempts, 3);
      expect(recordedDelays.length, 2);

      await expectLater(
        () => api.post('/api/reservations/hold', body: {'tripId': 't1', 'seatNo': 1}),
        throwsA(isA<OfflineException>()),
      );
      expect(postAttempts, 1);
    });
  });

  group('LoginScreen & RegisterScreen widgets', () {
    Widget wrap(Widget child, {Size size = const Size(360, 800)}) {
      return MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: child,
        ),
      );
    }

    testWidgets('LoginScreen switches EN/AM/AO without overflow and validates phone',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          LoginScreen(
            authService: null,
            localeController: locale,
            onAuthenticated: (_) {},
          ),
        ),
      );

      expect(find.text('Welcome back!'), findsOneWidget);
      await tester.tap(find.text('AM'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings(AppLocale.am).welcomeBack), findsOneWidget);

      await tester.tap(find.text('AO'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings(AppLocale.ao).welcomeBack), findsOneWidget);

      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in').last);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings(AppLocale.en).invalidPhoneError), findsOneWidget);
    });

    testWidgets('LoginScreen renders 10 Login Lockout state when locked', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          LoginScreen(
            authService: null,
            localeController: locale,
            onAuthenticated: (_) {},
            initialLockedUntil: DateTime.now().add(const Duration(minutes: 15)),
          ),
        ),
      );

      expect(find.textContaining('Locked for '), findsOneWidget);
      expect(find.text('Recover via SMS OTP'), findsOneWidget);
      expect(find.text('5 failed attempts'), findsOneWidget);
    });

    testWidgets('RegisterScreen language cards switch locale cleanly', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          RegisterScreen(
            authService: null,
            localeController: locale,
            onAuthenticated: (_) {},
          ),
        ),
      );

      expect(find.text('Hey, welcome!'), findsOneWidget);
      await tester.tap(find.text('አማ'));
      await tester.pumpAndSettle();
      expect(locale.locale, AppLocale.am);
      expect(find.text(AppStrings(AppLocale.am).heyWelcome), findsOneWidget);

      await tester.tap(find.text('Oromo'));
      await tester.pumpAndSettle();
      expect(locale.locale, AppLocale.ao);
      expect(find.text(AppStrings(AppLocale.ao).heyWelcome), findsOneWidget);
    });
  });
}
