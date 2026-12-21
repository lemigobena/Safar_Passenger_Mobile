import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../models/reservation_model.dart';

/// Result envelope for `GET /api/passengers/tickets` with offline fallback info.
class TicketsResult {
  final List<ReservationModel> tickets;
  final bool isOffline;
  final DateTime? syncedAt;

  const TicketsResult({
    required this.tickets,
    this.isOffline = false,
    this.syncedAt,
  });
}

/// Seat map, 10-minute seat hold/release, and passenger tickets service.
class ReservationService {
  final ApiClient? apiClient;
  final LocalCache? cache;

  const ReservationService({this.apiClient, this.cache});

  /// Builds a realistic `2+2` demo seat map for offline UI preview & tests.
  static SeatMapResult buildMockSeatMap({
    String tripId = 'MOCK-TRIP',
    int capacity = 16,
  }) {
    final now = DateTime.now();
    final seats = List<SeatModel>.generate(capacity, (index) {
      final seatNo = index + 1;
      if (seatNo == 1 || seatNo == 2 || seatNo == 5 || seatNo == 9) {
        return SeatModel(seatNo: seatNo, status: SeatAvailability.booked);
      }
      if (seatNo == 3) {
        return SeatModel(
          seatNo: seatNo,
          status: SeatAvailability.locked,
          lockedUntil: now.add(const Duration(minutes: 9, seconds: 42)),
        );
      }
      if (seatNo == 10) {
        return SeatModel(
          seatNo: seatNo,
          status: SeatAvailability.locked,
          lockedUntil: now.add(const Duration(minutes: 8, seconds: 15)),
        );
      }
      return SeatModel(seatNo: seatNo, status: SeatAvailability.available);
    });

    final available =
        seats.where((s) => s.status == SeatAvailability.available).length;
    final locked =
        seats.where((s) => s.status == SeatAvailability.locked).length;
    final booked =
        seats.where((s) => s.status == SeatAvailability.booked).length;

    return SeatMapResult(
      tripId: tripId,
      seatCapacity: capacity,
      availableSeats: available,
      lockedSeats: locked,
      bookedSeats: booked,
      seats: seats,
    );
  }

  Future<SeatMapResult> fetchSeatMap(String tripId) async {
    final client = apiClient;
    if (client == null) {
      return buildMockSeatMap(tripId: tripId);
    }

    final data = await client.get('/api/trips/$tripId/seats');
    return SeatMapResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Holds a seat for 10 minutes. Throws [ConflictException] on `409 Conflict`.
  Future<HoldResult> holdSeat({
    required String tripId,
    required int seatNo,
    int fallbackFare = 0,
  }) async {
    final client = apiClient;
    if (client == null) {
      return HoldResult(
        reservationId: 'MOCK-RES-$seatNo',
        bookingCode: 'SFR-MOCK$seatNo',
        tripId: tripId,
        seatNo: seatNo,
        lockedUntil: DateTime.now().add(const Duration(minutes: 10)),
        amountEtb: fallbackFare,
      );
    }

    final data = await client.post(
      '/api/reservations/hold',
      body: {
        'tripId': tripId,
        'seatNo': seatNo,
        'channel': 'Mobile',
      },
    );
    return HoldResult.fromJson(
      Map<String, dynamic>.from(data as Map),
      fallbackFare: fallbackFare,
    );
  }

  /// Releases an active seat hold. Idempotent; throws [GoneException] on `410`.
  Future<void> releaseHold(String reservationId) async {
    final client = apiClient;
    if (client == null || reservationId.startsWith('MOCK-')) return;

    await client.delete(
      '/api/reservations/release',
      body: {'reservationId': reservationId},
    );
  }

  /// FR-08 / US-06: Cancels a `Locked` or `Confirmed` reservation before
  /// departure and within the cutoff window (`RefundPending` if paid).
  Future<Map<String, dynamic>> cancelReservation(String reservationId) async {
    final client = apiClient;
    if (client == null || reservationId.startsWith('MOCK-')) {
      return const {'alreadyCancelled': false};
    }

    final data = await client.post('/api/reservations/$reservationId/cancel');
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }

  /// Fetches passenger tickets (`confirmed` or `all`) with offline cache fallback.
  Future<TicketsResult> fetchMyTickets({String status = 'all'}) async {
    final client = apiClient;
    if (client == null) {
      final cachedRaw = cache?.getCachedTickets() ?? const [];
      return TicketsResult(
        tickets: cachedRaw.map(ReservationModel.fromJson).toList(),
        isOffline: false,
        syncedAt: cache?.getTicketsSyncedAt(),
      );
    }

    try {
      final data = await client.get(
        '/api/passengers/tickets',
        query: {'status': status},
      );
      final rawList = data is List
          ? data
          : (data is Map && data['items'] is List ? data['items'] as List : const []);

      final tickets = rawList
          .whereType<Map>()
          .map((e) => ReservationModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      await cache?.setCachedTickets(tickets.map((t) => t.toJson()).toList());

      return TicketsResult(
        tickets: tickets,
        isOffline: false,
        syncedAt: DateTime.now(),
      );
    } on OfflineException {
      final cachedRaw = cache?.getCachedTickets() ?? const [];
      return TicketsResult(
        tickets: cachedRaw.map(ReservationModel.fromJson).toList(),
        isOffline: true,
        syncedAt: cache?.getTicketsSyncedAt(),
      );
    }
  }
}
