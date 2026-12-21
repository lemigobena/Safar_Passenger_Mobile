import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:safar_passenger_mobile/core/network/api_client.dart';
import 'package:safar_passenger_mobile/features/auth/services/auth_service.dart';
import 'package:safar_passenger_mobile/features/payments/services/payment_service.dart';
import 'package:safar_passenger_mobile/features/reservations/models/reservation_model.dart';
import 'package:safar_passenger_mobile/features/reservations/services/reservation_service.dart';
import 'package:safar_passenger_mobile/features/trips/services/trip_service.dart';

const bool _runLive = bool.fromEnvironment('RUN_LIVE_E2E');
const String _baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:3000',
);

void main() {
  test(
    'Live E2E against Safar_Backend (API-157–159)',
    () async {
      String? token1;
      String? token2;

      final api1 = ApiClient(baseUrl: _baseUrl, tokenProvider: () => token1);
      final api2 = ApiClient(baseUrl: _baseUrl, tokenProvider: () => token2);

      final auth1 = AuthService(apiClient: api1);
      final auth2 = AuthService(apiClient: api2);
      final trips = TripService(apiClient: api1);
      final res1 = ReservationService(apiClient: api1);
      final res2 = ReservationService(apiClient: api2);
      final pay1 = PaymentService(apiClient: api1);

      final rng = Random();
      final suffix = (10000000 + rng.nextInt(89999999)).toString();
      final phone1 = '+2519$suffix';
      final suffix2 = (10000000 + rng.nextInt(89999999)).toString();
      final phone2 = '+2519$suffix2';
      const password = 'E2ePassword123';

      // 1. Register & login Passenger 1 + FetchMe + Profile PATCH
      final reg1 = await auth1.register(
        name: 'Flutter E2E One',
        phone: phone1,
        password: password,
        preferredLang: 'EN',
      );
      token1 = reg1.token;
      expect(reg1.user.name, 'Flutter E2E One');

      final login1 = await auth1.login(phone: phone1, password: password);
      token1 = login1.token;
      expect(login1.token, isNotEmpty);

      final me1 = await auth1.fetchMe();
      expect(me1.phone, phone1);

      final updated = await auth1.updateProfile(
        name: 'Flutter E2E Updated',
        preferredLang: 'AM',
      );
      expect(updated.name, 'Flutter E2E Updated');
      expect(updated.preferredLang, 'AM');

      // 2. Routes & Trip Search
      final routes = await trips.fetchRoutes();
      expect(routes, isNotEmpty);

      final tripSearch = await trips.searchTrips();
      expect(tripSearch.isOffline, isFalse);
      expect(tripSearch.trips, isNotEmpty);
      final trip = tripSearch.trips.first;

      // 3. Trip Request (Demand Signal)
      final createdReq = await trips.createTripRequest(
        routeId: routes.first.id,
        requestedDate: DateTime.now().add(const Duration(days: 2)),
        seatsRequested: 2,
      );
      expect(createdReq.seatsRequested, 2);

      final allReqs = await trips.fetchTripRequests();
      expect(allReqs.any((r) => r.id == createdReq.id), isTrue);

      // 4. Seat map + Hold seat
      final seatMap = await res1.fetchSeatMap(trip.id);
      expect(seatMap.seats, isNotEmpty);
      final freeSeat = seatMap.seats.firstWhere(
        (s) => s.status == SeatAvailability.available,
      );

      final hold1 = await res1.holdSeat(
        tripId: trip.id,
        seatNo: freeSeat.seatNo,
        fallbackFare: trip.fareEtb,
      );
      expect(hold1.reservationId, isNotEmpty);
      expect(hold1.seatNo, freeSeat.seatNo);

      // 5. 409 Conflict from Passenger 2 trying same seat
      final reg2 = await auth2.register(
        name: 'Flutter E2E Two',
        phone: phone2,
        password: password,
        preferredLang: 'AO',
      );
      token2 = reg2.token;

      await expectLater(
        () => res2.holdSeat(tripId: trip.id, seatNo: freeSeat.seatNo),
        throwsA(isA<ConflictException>()),
      );

      // 6. 403 PAY_AT_STATION blocked
      await expectLater(
        () => api1.post(
          '/api/payments/initiate',
          body: {
            'reservationId': hold1.reservationId,
            'provider': 'TELEBIRR',
            'method': 'PAY_AT_STATION',
          },
        ),
        throwsA(
          isA<ForbiddenException>().having(
            (e) => e.code,
            'code',
            'PAY_AT_STATION_NOT_ALLOWED',
          ),
        ),
      );

      // 7. Initiate Mobile Money (Telebirr) + poll status
      final payInit = await pay1.initiatePayment(
        reservationId: hold1.reservationId,
        provider: MobileMoneyProvider.telebirr,
        payerPhone: phone1,
      );
      expect(payInit.txRef, isNotEmpty);

      final payStatus = await pay1.fetchPaymentStatus(payInit.txRef);
      expect(payStatus.txRef, payInit.txRef);

      // 8. Tickets & Refunds read endpoints
      final tickets = await res1.fetchMyTickets(status: 'all');
      expect(tickets.isOffline, isFalse);

      final refunds = await pay1.fetchRefunds();
      expect(refunds, isA<List<RefundItem>>());

      // 9. Clean up hold1 (release)
      await res1.releaseHold(hold1.reservationId);

      // 10. *842# USSD welcome menu
      final ussd = await trips.sendUssdInput(
        sessionId: 'FLUTTER-E2E-$suffix',
        phoneNumber: phone1,
        text: '',
      );
      expect(ussd.type, 'CON');
      expect(ussd.message, isNotEmpty);

      // 11. 403 ACCOUNT_LOCKED after 5 wrong passwords on Passenger 2
      LockoutException? caughtLockout;
      for (var i = 0; i < 6; i++) {
        try {
          await auth2.login(phone: phone2, password: 'WrongPassword!');
        } on LockoutException catch (e) {
          caughtLockout = e;
          break;
        } on UnauthorizedException {
          // Expected for attempts 1..4
        }
      }
      expect(caughtLockout, isNotNull);
      expect(caughtLockout!.code, 'ACCOUNT_LOCKED');
      expect(caughtLockout.retryAfter, isNotNull);

      api1.close();
      api2.close();
    },
    skip: !_runLive ? 'Set --dart-define=RUN_LIVE_E2E=true with Safar_Backend running' : null,
  );
}
