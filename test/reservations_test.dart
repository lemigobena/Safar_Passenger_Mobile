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
import 'package:safar_passenger_mobile/features/reservations/models/reservation_model.dart';
import 'package:safar_passenger_mobile/features/reservations/screens/seat_selection_screen.dart';
import 'package:safar_passenger_mobile/features/reservations/services/reservation_service.dart';
import 'package:safar_passenger_mobile/features/trips/services/trip_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Reservation models & service', () {
    test('parses SeatMapResult, HoldResult, and ReservationModel QR', () {
      final map = SeatMapResult.fromJson({
        'trip': {'id': 'trip-1'},
        'seatCapacity': 4,
        'availableSeats': 2,
        'lockedSeats': 1,
        'bookedSeats': 1,
        'seats': [
          {'seatNo': 1, 'status': 'booked', 'isMine': false},
          {'seatNo': 2, 'status': 'locked', 'isMine': true, 'lockedUntil': '2026-12-20T20:00:00.000Z'},
          {'seatNo': 3, 'status': 'available', 'isMine': false},
          {'seatNo': 4, 'status': 'available', 'isMine': false},
        ],
      });
      expect(map.seats.length, 4);
      expect(map.seats[0].status, SeatAvailability.booked);
      expect(map.seats[1].isMine, isTrue);

      final hold = HoldResult.fromJson({
        'reservation': {
          'id': 'res-1',
          'bookingCode': 'SFR-4912',
          'tripId': 'trip-1',
          'seatNo': 4,
          'lockedUntil': '2026-12-20T20:10:00.000Z',
          'amountEtb': 650,
        },
      });
      expect(hold.bookingCode, 'SFR-4912');
      expect(hold.seatNo, 4);

      final ticket = ReservationModel.fromJson({
        'id': 'res-1',
        'bookingCode': 'SFR-4912',
        'origin': 'Addis Ababa',
        'destination': 'Hawassa',
        'departureTime': '2026-12-20T06:00:00.000Z',
        'plateNo': 'ET-2-91034',
        'seatNo': 4,
        'amountEtb': 650,
        'status': 'Confirmed',
        'qr': {'token': 'signed-qr-token', 'signature': 'sig123'},
      });
      expect(ticket.isConfirmed, isTrue);
      expect(ticket.qrToken, 'signed-qr-token');
      expect(ticket.plateNo, 'ET-2-91034');
    });

    test('maps 409 Conflict on holdSeat and 410 Gone on releaseHold', () async {
      final client = MockClient((req) async {
        if (req.url.path == '/api/reservations/hold') {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {
                'code': 'SEAT_ALREADY_LOCKED',
                'message': 'Seat is already held',
              },
            }),
            409,
          );
        }
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {
              'code': 'RESERVATION_LOCK_EXPIRED',
              'message': 'Hold expired',
            },
          }),
          410,
        );
      });

      final service = ReservationService(
        apiClient: ApiClient(baseUrl: 'http://test.local', client: client),
      );

      await expectLater(
        () => service.holdSeat(tripId: 't1', seatNo: 4),
        throwsA(isA<ConflictException>()),
      );
      await expectLater(
        () => service.releaseHold('res-1'),
        throwsA(isA<GoneException>()),
      );
    });

    test('fetchMyTickets caches online tickets and falls back offline', () async {
      SharedPreferences.setMockInitialValues({});
      final cache = await LocalCache.create();
      var online = true;
      final client = MockClient((req) async {
        if (!online) throw const SocketException('offline');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 'res-1',
                'bookingCode': 'SFR-4912',
                'origin': 'Addis Ababa',
                'destination': 'Hawassa',
                'departureTime': '09:00',
                'plateNo': 'ET-2-91034',
                'seatNo': 4,
                'amountEtb': 650,
                'status': 'Confirmed',
                'qr': {'token': 'tok-123'},
              },
            ],
          }),
          200,
        );
      });

      final service = ReservationService(
        apiClient: ApiClient(
          baseUrl: 'http://test.local',
          client: client,
          delayFn: (_) async {},
        ),
        cache: cache,
      );

      final resOnline = await service.fetchMyTickets();
      expect(resOnline.isOffline, isFalse);
      expect(resOnline.tickets.single.bookingCode, 'SFR-4912');

      online = false;
      final resOffline = await service.fetchMyTickets();
      expect(resOffline.isOffline, isTrue);
      expect(resOffline.tickets.single.qrToken, 'tok-123');
    });
  });

  group('SeatSelectionScreen widgets', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 800)),
          child: child,
        ),
      );
    }

    testWidgets('selects free seat on 2+2 map and shows 10m timer + amber CTA',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          SeatSelectionScreen(
            trip: TripService.mockTrips.first,
            localeController: locale,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Driver'), findsOneWidget);
      expect(find.text('AISLE'), findsOneWidget);

      await tester.tap(find.text('S4'));
      await tester.pump();

      expect(find.text('Seat S4'), findsOneWidget);
      expect(find.text('Continue to Pay · 650 ETB'), findsOneWidget);

      await locale.setLocale(AppLocale.am);
      await tester.pump();
      expect(find.text(AppStrings(AppLocale.am).driverLabel), findsOneWidget);
    });

    testWidgets('renders 09 Seat Conflict & Hold Expiry notice cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          SeatSelectionScreen(
            trip: TripService.mockTrips.first,
            localeController: locale,
            initialConflictSeatNo: 4,
            initialExpired: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Seat S4 Just Taken'), findsOneWidget);
      expect(
        find.text('10m hold expired — no funds charged'),
        findsOneWidget,
      );
      expect(find.textContaining('Pick Seat S'), findsOneWidget);
    });
  });
}
