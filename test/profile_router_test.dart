import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_passenger_mobile/core/l10n/app_strings.dart';
import 'package:safar_passenger_mobile/core/l10n/locale_controller.dart';
import 'package:safar_passenger_mobile/core/network/api_client.dart';
import 'package:safar_passenger_mobile/core/router/app_router.dart';
import 'package:safar_passenger_mobile/core/theme/app_theme.dart';
import 'package:safar_passenger_mobile/features/auth/services/auth_service.dart';
import 'package:safar_passenger_mobile/features/profile/screens/profile_screen.dart';
import 'package:safar_passenger_mobile/features/reservations/models/reservation_model.dart';
import 'package:safar_passenger_mobile/shared/models/user_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleUser = UserModel(
    id: 'u-1',
    name: 'Abebe Kebede',
    phone: '+251911234567',
    preferredLang: 'EN',
  );

  const sampleHistory = [
    ReservationModel(
      bookingCode: 'SFR-4912',
      route: 'Addis Ababa → Hawassa',
      origin: 'Addis Ababa',
      destination: 'Hawassa',
      departureTime: '09:00',
      plateNo: 'ET-2-91034',
      seatNo: 4,
      amountEtb: 650,
      status: 'Confirmed',
    ),
  ];

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 800)),
        child: child,
      ),
    );
  }

  testWidgets('ProfileScreen switches EN/AM/AO, updates name via API, and logs out',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final locale = LocaleController();
    var currentUser = sampleUser;
    var loggedOut = false;
    var patchCalled = false;

    final client = MockClient((req) async {
      if (req.url.path == '/api/passengers/profile' && req.method == 'PATCH') {
        patchCalled = true;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 'u-1',
              'name': body['name'] ?? currentUser.name,
              'phone': currentUser.phone,
              'preferredLang': body['preferredLang'] ?? currentUser.preferredLang,
            },
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });
    final auth = AuthService(
      apiClient: ApiClient(baseUrl: 'http://test.local', client: client),
    );

    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: ProfileScreen(
            user: currentUser,
            localeController: locale,
            historyTickets: sampleHistory,
            authService: auth,
            onUserUpdated: (u) => currentUser = u,
            onOpenTicket: (_) {},
            onDialUssd: () {},
            onLogout: () => loggedOut = true,
          ),
        ),
      ),
    );

    expect(find.text('AK'), findsOneWidget);
    expect(find.text('Abebe Kebede'), findsOneWidget);
    expect(find.text('Trip History'), findsOneWidget);
    expect(find.text('Addis Ababa → Hawassa'), findsOneWidget);

    await tester.tap(find.text('አማ'));
    await tester.pumpAndSettle();
    expect(locale.locale, AppLocale.am);
    expect(patchCalled, isTrue);
    expect(find.text(AppStrings(AppLocale.am).tripHistory), findsOneWidget);

    await tester.tap(find.text('Oromo'));
    await tester.pumpAndSettle();
    expect(locale.locale, AppLocale.ao);

    await tester.tap(find.text(AppStrings(AppLocale.ao).logout));
    expect(loggedOut, isTrue);
  });

  testWidgets('AppRouter navigates across Search, Tickets, Profile and logs out',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final locale = LocaleController();
    await tester.pumpWidget(
      wrap(
        AppRouter(
          localeController: locale,
          initialUser: sampleUser,
          initialSkipAuthCheck: true,
        ),
      ),
    );

    expect(find.text('Find an Intercity Trip'), findsOneWidget);

    await tester.tap(find.text('Tickets'));
    await tester.pumpAndSettle();
    expect(find.text('SFR-4912'), findsOneWidget);
    expect(find.text('PAID'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Abebe Kebede'), findsOneWidget);
    expect(find.text('Trip History'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back!'), findsOneWidget);
  });
}
