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
import 'package:safar_passenger_mobile/features/trips/models/trip_model.dart';
import 'package:safar_passenger_mobile/features/trips/screens/request_trip_screen.dart';
import 'package:safar_passenger_mobile/features/trips/screens/search_trips_screen.dart';
import 'package:safar_passenger_mobile/features/trips/screens/trip_details_screen.dart';
import 'package:safar_passenger_mobile/features/trips/services/trip_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TripModel & TripService', () {
    test('TripModel.fromJson derives coach/minibus, low seats, and duration', () {
      final trip = TripModel.fromJson({
        'id': 't1',
        'routeId': 'r1',
        'origin': 'Addis Ababa',
        'destination': 'Hawassa',
        'originStation': {'name': 'Mercato', 'city': 'Addis Ababa'},
        'destinationStation': {'name': 'Hawassa Bus Terminal', 'city': 'Hawassa'},
        'departureTime': '2026-12-20T06:00:00.000Z',
        'plateNo': 'ET-2-91034',
        'fareEtb': 650,
        'distanceKm': 270,
        'availableSeats': 4,
        'capacity': 15,
        'status': 'Boarding',
      });

      expect(trip.isCoach, isFalse);
      expect(trip.vehicleLabel, 'Minibus');
      expect(trip.isLowSeats, isTrue);
      expect(trip.estimatedDurationLabel, '4h 30m');
      expect(trip.estimatedArrivalClock, isNotNull);
    });

    test('searchTrips caches online results and falls back offline', () async {
      SharedPreferences.setMockInitialValues({});
      final cache = await LocalCache.create();
      var online = true;

      final client = MockClient((req) async {
        if (!online) throw const SocketException('offline');
        if (req.url.path == '/api/passengers/trips') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'trip-1',
                  'routeId': 'route-1',
                  'origin': 'Addis Ababa',
                  'destination': 'Hawassa',
                  'originStation': {'name': 'Mercato', 'city': 'Addis Ababa'},
                  'destinationStation': {'name': 'Hawassa', 'city': 'Hawassa'},
                  'departureTime': '2026-12-20T06:00:00.000Z',
                  'plateNo': 'ET-2-91034',
                  'fareEtb': 650,
                  'distanceKm': 270,
                  'availableSeats': 12,
                  'capacity': 44,
                  'status': 'Boarding',
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/passengers/routes') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': '11111111-1111-4111-8111-111111111111',
                  'origin': 'Addis Ababa',
                  'destination': 'Hawassa',
                  'officialFare': 650,
                  'distanceKm': 270,
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/passengers/trip-requests' && req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['routeId'], '11111111-1111-4111-8111-111111111111');
          expect(body['seatsRequested'], 2);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'req-1',
                'routeId': body['routeId'],
                'seatsRequested': 2,
                'status': 'Open',
              },
            }),
            201,
          );
        }
        return http.Response('{}', 404);
      });

      final api = ApiClient(
        baseUrl: 'http://test.local',
        client: client,
        delayFn: (_) async {},
      );
      final service = TripService(apiClient: api, cache: cache);

      final routes = await service.fetchRoutes();
      expect(routes.single.officialFareEtb, 650);

      final onlineRes = await service.searchTrips(origin: 'Addis');
      expect(onlineRes.isOffline, isFalse);
      expect(onlineRes.trips.length, 1);

      online = false;
      final offlineRes = await service.searchTrips(origin: 'Addis');
      expect(offlineRes.isOffline, isTrue);
      expect(offlineRes.trips.length, 1);
      expect(offlineRes.syncedAt, isNotNull);

      online = true;
      final created = await service.createTripRequest(
        routeId: '11111111-1111-4111-8111-111111111111',
        requestedDate: DateTime(2026, 12, 22),
        seatsRequested: 2,
      );
      expect(created.seatsRequested, 2);
    });
  });

  group('Trips screens widgets', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 800)),
          child: child,
        ),
      );
    }

    testWidgets('SearchTripsScreen renders timeline cards and switches AM/AO cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: SearchTripsScreen(
              localeController: locale,
              onBooked: (_, _, _) {},
            ),
          ),
        ),
      );

      expect(find.text('Find an Intercity Trip'), findsOneWidget);
      expect(find.text('Official MoL fares'), findsOneWidget);
      expect(find.text('Offline? Dial *842#'), findsOneWidget);

      await locale.setLocale(AppLocale.am);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings(AppLocale.am).findIntercityTrip), findsOneWidget);

      await locale.setLocale(AppLocale.ao);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings(AppLocale.ao).findIntercityTrip), findsOneWidget);
    });

    testWidgets('TripDetailsScreen & RequestTripScreen render without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final locale = LocaleController();
      await tester.pumpWidget(
        wrap(
          TripDetailsScreen(
            trip: TripService.mockTrips.first,
            localeController: locale,
            onSelectSeat: () {},
          ),
        ),
      );
      expect(find.text('Select Seat'), findsOneWidget);
      expect(find.text('ET-2-91034'), findsOneWidget);

      await tester.pumpWidget(
        wrap(
          RequestTripScreen(
            localeController: locale,
            timeLabel: '18:00',
          ),
        ),
      );
      expect(find.text('No trips at 18:00'), findsOneWidget);
      expect(find.text('Submit Trip Request'), findsOneWidget);
      expect(find.text('Open Demand · Drivers see route demand'), findsOneWidget);
    });
  });
}
