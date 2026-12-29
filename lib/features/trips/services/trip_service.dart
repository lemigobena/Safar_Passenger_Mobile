import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../models/trip_model.dart';

/// Result envelope for trip search including offline cache state.
class TripSearchResult {
  final List<TripModel> trips;
  final bool isOffline;
  final DateTime? syncedAt;

  const TripSearchResult({
    required this.trips,
    this.isOffline = false,
    this.syncedAt,
  });
}

/// Response from `POST /api/ussd/passenger/simulator` (`*842#` menu fallback).
class UssdResponse {
  final String type; // `CON` or `END`
  final String message;
  final String? bookingCode;

  const UssdResponse({
    required this.type,
    required this.message,
    this.bookingCode,
  });

  bool get isEnded => type.toUpperCase() == 'END';

  factory UssdResponse.fromJson(Map<String, dynamic> json) {
    final raw = (json['response'] ?? json['message'] ?? json['text'] ?? '').toString();
    final cleaned = raw.replaceFirst(RegExp(r'^(CON|END)\s+'), '');
    return UssdResponse(
      type: (json['type'] ?? 'CON').toString(),
      message: cleaned,
      bookingCode: json['bookingCode']?.toString(),
    );
  }
}

/// Trips, routes, demand-signal requests, and `*842#` USSD service.
class TripService {
  final ApiClient? apiClient;
  final LocalCache? cache;

  const TripService({this.apiClient, this.cache});

  /// Demo fallback trips preserved for offline UI preview & smoke tests.
  static const List<TripModel> mockTrips = [
    TripModel(
      id: 'TRP-2026-081',
      origin: 'Addis Ababa',
      destination: 'Hawassa',
      originStationName: 'Mercato',
      destinationStationName: 'Hawassa',
      departureTime: '09:00',
      distanceKm: 275,
      plateNo: 'ET-2-91034',
      fareEtb: 650,
      availableSeats: 12,
      capacity: 44,
      status: 'Boarding',
    ),
    TripModel(
      id: 'TRP-2026-082',
      origin: 'Addis Ababa',
      destination: 'Adama',
      originStationName: 'Mercato',
      destinationStationName: 'Adama',
      departureTime: '08:30',
      distanceKm: 100,
      plateNo: 'OR-2-77412',
      fareEtb: 180,
      availableSeats: 5,
      capacity: 15,
      status: 'Boarding',
    ),
    TripModel(
      id: 'TRP-2026-083',
      origin: 'Addis Ababa',
      destination: 'Bahir Dar',
      originStationName: 'Mercato',
      destinationStationName: 'Bahir Dar',
      departureTime: '09:00',
      distanceKm: 560,
      plateNo: 'OR-3-19044',
      fareEtb: 1200,
      availableSeats: 11,
      capacity: 45,
      status: 'Announced',
    ),
  ];

  static String formatApiDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<List<RouteModel>> fetchRoutes() async {
    final client = apiClient;
    if (client == null) return const [];
    final data = await client.get('/api/passengers/routes');
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => RouteModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    if (data is Map && data['items'] is List) {
      return (data['items'] as List)
          .whereType<Map>()
          .map((e) => RouteModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  Future<TripSearchResult> searchTrips({
    String? origin,
    String? destination,
    DateTime? date,
    int page = 1,
    int limit = 20,
  }) async {
    final client = apiClient;
    if (client == null) {
      final filtered = _filterLocalTrips(mockTrips, origin, destination);
      return TripSearchResult(trips: filtered, isOffline: false);
    }

    try {
      final data = await client.get(
        '/api/passengers/trips',
        query: {
          'origin': origin?.trim(),
          'destination': destination?.trim(),
          'date': date != null ? formatApiDate(date) : null,
          'page': page.toString(),
          'limit': limit.toString(),
        },
      );

      final rawList = data is List
          ? data
          : (data is Map && data['items'] is List ? data['items'] as List : const []);

      final trips = rawList
          .whereType<Map>()
          .map((e) => TripModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      await cache?.setCachedTrips(trips.map((t) => t.toJson()).toList());

      return TripSearchResult(
        trips: trips,
        isOffline: false,
        syncedAt: DateTime.now(),
      );
    } on OfflineException {
      final cachedRaw = cache?.getCachedTrips() ?? const [];
      final cachedTrips = cachedRaw.map(TripModel.fromJson).toList();
      final filtered = _filterLocalTrips(cachedTrips, origin, destination);
      return TripSearchResult(
        trips: filtered,
        isOffline: true,
        syncedAt: cache?.getTripsSyncedAt(),
      );
    }
  }

  Future<TripRequestModel> createTripRequest({
    required String routeId,
    required DateTime requestedDate,
    String? timeWindow,
    int seatsRequested = 1,
  }) async {
    final client = apiClient;
    if (client == null) {
      throw const OfflineException('Connect to the Safar server to submit a request.');
    }

    final data = await client.post(
      '/api/passengers/trip-requests',
      body: {
        'routeId': routeId,
        'requestedDate': timeWindow != null
            ? formatApiDate(requestedDate)
            : requestedDate.toUtc().toIso8601String(),
        'timeWindow': ?timeWindow,
        'seatsRequested': seatsRequested.clamp(1, 10),
        'channel': 'Mobile',
      },
    );

    final map = data is Map
        ? (data['tripRequest'] is Map
            ? Map<String, dynamic>.from(data['tripRequest'] as Map)
            : Map<String, dynamic>.from(data))
        : <String, dynamic>{};

    return TripRequestModel.fromJson(map);
  }

  Future<List<TripRequestModel>> fetchTripRequests() async {
    final client = apiClient;
    if (client == null) return const [];
    final data = await client.get('/api/passengers/trip-requests');
    final list = data is List
        ? data
        : (data is Map && data['items'] is List ? data['items'] as List : const []);
    return list
        .whereType<Map>()
        .map((e) => TripRequestModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<DemandSummaryModel>> fetchDemandSummary({
    String? routeId,
    String? dateEat,
    String? timeWindow,
    String? origin,
    String? destination,
  }) async {
    final client = apiClient;
    if (client == null) return const [];
    final data = await client.get(
      '/api/passengers/demand',
      query: {
        'routeId': routeId?.trim(),
        'date': dateEat?.trim(),
        'timeWindow': timeWindow?.trim(),
        'origin': origin?.trim(),
        'destination': destination?.trim(),
      },
    );
    final list = data is List
        ? data
        : (data is Map && data['items'] is List ? data['items'] as List : const []);
    return list
        .whereType<Map>()
        .map((e) => DemandSummaryModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<DemandNotificationModel>> fetchNotifications() async {
    final client = apiClient;
    if (client == null) return const [];
    final data = await client.get('/api/passengers/notifications');
    final list = data is List
        ? data
        : (data is Map && data['items'] is List ? data['items'] as List : const []);
    return list
        .whereType<Map>()
        .map((e) => DemandNotificationModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<UssdResponse> sendUssdInput({
    required String sessionId,
    String? phoneNumber,
    required String text,
  }) async {
    final client = apiClient;
    if (client == null) {
      throw const OfflineException('Offline — dial *842# directly from your GSM keypad.');
    }
    final data = await client.post(
      '/api/ussd/passenger/simulator',
      body: {
        'sessionId': sessionId,
        'text': text,
        'serviceCode': AppConfig.ussdCode,
      },
    );
    return UssdResponse.fromJson(Map<String, dynamic>.from(data as Map));
  }

  List<TripModel> _filterLocalTrips(
    List<TripModel> source,
    String? origin,
    String? destination,
  ) {
    final o = origin?.trim().toLowerCase() ?? '';
    final d = destination?.trim().toLowerCase() ?? '';
    return source.where((t) {
      final originOk = o.isEmpty ||
          t.origin.toLowerCase().contains(o) ||
          t.originStationName.toLowerCase().contains(o);
      final destOk = d.isEmpty ||
          t.destination.toLowerCase().contains(d) ||
          t.destinationStationName.toLowerCase().contains(d);
      return originOk && destOk;
    }).toList();
  }
}
