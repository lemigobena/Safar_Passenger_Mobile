import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_passenger_mobile/core/l10n/app_strings.dart';
import 'package:safar_passenger_mobile/core/l10n/locale_controller.dart';
import 'package:safar_passenger_mobile/core/network/api_client.dart';
import 'package:safar_passenger_mobile/core/theme/app_theme.dart';
import 'package:safar_passenger_mobile/features/payments/screens/payment_screen.dart';
import 'package:safar_passenger_mobile/features/payments/services/payment_service.dart';
import 'package:safar_passenger_mobile/features/reservations/models/reservation_model.dart';
import 'package:safar_passenger_mobile/features/reservations/screens/cancellation_refund_screen.dart';
import 'package:safar_passenger_mobile/features/reservations/screens/my_tickets_screen.dart';
import 'package:safar_passenger_mobile/features/reservations/screens/offline_ticket_view.dart';
import 'package:safar_passenger_mobile/features/trips/services/trip_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleTicket = ReservationModel(
    id: 'res-1',
    tripId: 'trip-1',
    bookingCode: 'SFR-4912',
    route: 'Addis Ababa → Hawassa',
    origin: 'Addis Ababa',
    destination: 'Hawassa',
    departureTime: '09:00',
    plateNo: 'ET-2-91034',
    seatNo: 4,
    amountEtb: 650,
    status: 'Confirmed',
    qrToken: 'signed-jwt-qr-token-123456',
  );

  group('PaymentService contract', () {
    test('sends MobileMoney only and parses refunds response', () async {
      final client = MockClient((req) async {
        if (req.url.path == '/api/payments/initiate') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['method'], 'MobileMoney');
          expect(body['provider'], 'CBE_BIRR');
          expect(body['payerPhone'], '+251911234567');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'payment': {
                  'txRef': 'SFR-TX-1234',
                  'amountEtb': 650,
                  'provider': 'CBE_BIRR',
                  'status': 'Pending',
                },
              },
            }),
            201,
          );
        }
        if (req.url.path == '/api/payments/refunds') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'paymentId': 'pay-1',
                  'txRef': 'SFR-TX-9999',
                  'amountEtb': 650,
                  'status': 'RefundPending',
                  'step': 2,
                  'reservation': {
                    'bookingCode': 'SFR-4912',
                    'seatNo': 4,
                    'route': 'Addis Ababa - Hawassa',
                    'plateNo': 'ET-2-91034',
                  },
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final service = PaymentService(
        apiClient: ApiClient(baseUrl: 'http://test.local', client: client),
      );

      final init = await service.initiatePayment(
        reservationId: 'res-1',
        provider: MobileMoneyProvider.cbeBirr,
        payerPhone: '0911 234 567',
      );
      expect(init.txRef, 'SFR-TX-1234');
      expect(init.provider, 'CBE_BIRR');

      final refunds = await service.fetchRefunds();
      expect(refunds.single.isCompleted, isFalse);
      expect(refunds.single.step, 2);
      expect(refunds.single.bookingCode, 'SFR-4912');
    });

    test('maps 403 PAY_AT_STATION_NOT_ALLOWED to ForbiddenException', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {
              'code': 'PAY_AT_STATION_NOT_ALLOWED',
              'message': 'Pay at station disabled',
            },
          }),
          403,
        );
      });

      final service = PaymentService(
        apiClient: ApiClient(baseUrl: 'http://test.local', client: client),
      );

      await expectLater(
        () => service.initiatePayment(
          reservationId: 'res-1',
          provider: MobileMoneyProvider.telebirr,
        ),
        throwsA(isA<ForbiddenException>()),
      );
    });
  });

  group('Payments & Tickets widgets', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 800)),
          child: child,
        ),
      );
    }

    testWidgets('PaymentScreen shows Telebirr & CBE Birr only (no M-Pesa)',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      final hold = HoldResult(
        reservationId: 'res-1',
        bookingCode: 'SFR-4912',
        tripId: 't1',
        seatNo: 4,
        lockedUntil: DateTime.now().add(const Duration(minutes: 9, seconds: 42)),
        amountEtb: 650,
      );

      await tester.pumpWidget(
        wrap(
          PaymentScreen(
            trip: TripService.mockTrips.first,
            hold: hold,
            localeController: locale,
            onPaid: (_) {},
          ),
        ),
      );

      expect(find.text('Telebirr'), findsOneWidget);
      expect(find.text('CBE Birr'), findsOneWidget);
      expect(find.text('M-Pesa'), findsNothing);
      expect(find.text('Pay 650 ETB via Telebirr'), findsOneWidget);

      await tester.tap(find.text('CBE Birr'));
      await tester.pump();
      expect(find.text('Pay 650 ETB via CBE Birr'), findsOneWidget);

      await locale.setLocale(AppLocale.am);
      await tester.pump();
      expect(find.text(AppStrings(AppLocale.am).checkoutTitle), findsOneWidget);
    });

    testWidgets('MyTicketsScreen renders notched QR pass and Cancel Trip',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      var cancelled = false;

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: MyTicketsScreen(
              tickets: const [sampleTicket],
              localeController: locale,
              onCancelTicket: (_) => cancelled = true,
            ),
          ),
        ),
      );

      expect(find.text('SFR-4912'), findsOneWidget);
      expect(find.text('PAID'), findsOneWidget);
      expect(find.text('Offline Ready'), findsOneWidget);
      expect(find.text('Cancel Trip'), findsOneWidget);

      await tester.tap(find.text('Cancel Trip'));
      expect(cancelled, isTrue);
    });

    testWidgets('OfflineTicketView and CancellationRefundScreen render cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: OfflineTicketView(
              ticket: sampleTicket,
              syncedAtLabel: '09:12',
              strings: locale.strings,
              onDialUssd: () {},
            ),
          ),
        ),
      );
      expect(find.text('OFFLINE PASS'), findsOneWidget);
      expect(find.text('Dial *842#'), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          CancellationRefundScreen(
            ticket: sampleTicket,
            localeController: locale,
            refund: const RefundItem(
              paymentId: 'pay-1',
              txRef: 'SFR-TX-9999',
              amountEtb: 650,
              status: 'RefundPending',
              step: 2,
              bookingCode: 'SFR-4912',
              seatNo: 4,
            ),
          ),
        ),
      );
      expect(find.text('CANCELLED'), findsOneWidget);
      expect(find.text('Seat Released'), findsOneWidget);
      expect(find.text('Telebirr Refund Pending'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
    });
  });
}
