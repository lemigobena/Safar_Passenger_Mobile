/// Active corridor route returned by `GET /api/passengers/routes`.
class RouteModel {
  final String id;
  final String origin;
  final String destination;
  final String originStationName;
  final String destinationStationName;
  final int officialFareEtb;
  final int? distanceKm;

  const RouteModel({
    required this.id,
    required this.origin,
    required this.destination,
    this.originStationName = '',
    this.destinationStationName = '',
    required this.officialFareEtb,
    this.distanceKm,
  });

  factory RouteModel.fromJson(Map<String, dynamic> json) {
    final originStation = json['originStation'] as Map?;
    final destStation = json['destinationStation'] as Map?;
    return RouteModel(
      id: (json['id'] ?? '').toString(),
      origin: (json['origin'] ?? originStation?['city'] ?? '').toString(),
      destination:
          (json['destination'] ?? destStation?['city'] ?? '').toString(),
      originStationName:
          (originStation?['name'] ?? json['originStationName'] ?? '').toString(),
      destinationStationName:
          (destStation?['name'] ?? json['destinationStationName'] ?? '')
              .toString(),
      officialFareEtb: _toInt(json['officialFare'] ?? json['fareEtb']),
      distanceKm: json['distanceKm'] != null ? _toInt(json['distanceKm']) : null,
    );
  }
}

/// Bookable trip summary matching `GET /api/passengers/trips`.
class TripModel {
  final String id;
  final String routeId;
  final String origin;
  final String destination;
  final String originStationName;
  final String destinationStationName;
  final String departureTime;
  final DateTime? plannedDeparture;
  final int? distanceKm;
  final String plateNo;
  final int fareEtb;
  final int availableSeats;
  final int capacity;
  final String status;
  final bool isFlagged;

  const TripModel({
    required this.id,
    this.routeId = '',
    required this.origin,
    required this.destination,
    this.originStationName = '',
    this.destinationStationName = '',
    required this.departureTime,
    this.plannedDeparture,
    this.distanceKm,
    required this.plateNo,
    required this.fareEtb,
    required this.availableSeats,
    required this.capacity,
    required this.status,
    this.isFlagged = false,
  });

  bool get isCoach => capacity >= 25;

  String get vehicleLabel => isCoach ? 'Coach' : 'Minibus';

  bool get isLowSeats => availableSeats > 0 && availableSeats <= 5;

  String get originSubtitle =>
      originStationName.isNotEmpty ? originStationName : origin;

  String get destinationSubtitle =>
      destinationStationName.isNotEmpty ? destinationStationName : destination;

  /// Display HH:mm time (24h tabular format matching Figma `03`).
  String get displayDepartureClock {
    final dt = plannedDeparture?.toLocal();
    if (dt != null) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return departureTime;
  }

  /// Estimated travel duration in minutes derived from `distanceKm` (~60 km/h avg).
  int? get estimatedDurationMinutes {
    final km = distanceKm;
    if (km == null || km <= 0) return null;
    final rawMinutes = (km / 60.0 * 60).round();
    // Round to nearest 15 minutes for readable display.
    return ((rawMinutes + 7) ~/ 15) * 15;
  }

  String? get estimatedDurationLabel {
    final mins = estimatedDurationMinutes;
    if (mins == null || mins <= 0) return null;
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String? get estimatedArrivalClock {
    final dt = plannedDeparture?.toLocal();
    final mins = estimatedDurationMinutes;
    if (dt == null || mins == null) return null;
    final arr = dt.add(Duration(minutes: mins));
    return '${arr.hour.toString().padLeft(2, '0')}:${arr.minute.toString().padLeft(2, '0')}';
  }

  factory TripModel.fromJson(Map<String, dynamic> json) {
    final originStation = json['originStation'] as Map?;
    final destStation = json['destinationStation'] as Map?;
    final rawDeparture =
        (json['plannedDeparture'] ?? json['departureTime'] ?? '').toString();
    final parsedDeparture = DateTime.tryParse(rawDeparture);

    return TripModel(
      id: (json['id'] ?? '').toString(),
      routeId: (json['routeId'] ?? '').toString(),
      origin: (json['origin'] ?? originStation?['city'] ?? '').toString(),
      destination:
          (json['destination'] ?? destStation?['city'] ?? '').toString(),
      originStationName:
          (originStation?['name'] ?? json['originStationName'] ?? '').toString(),
      destinationStationName:
          (destStation?['name'] ?? json['destinationStationName'] ?? '')
              .toString(),
      departureTime: rawDeparture,
      plannedDeparture: parsedDeparture,
      distanceKm: json['distanceKm'] != null ? _toInt(json['distanceKm']) : null,
      plateNo: (json['plateNo'] ?? '').toString(),
      fareEtb: _toInt(json['fareEtb'] ?? json['officialFare']),
      availableSeats: _toInt(json['availableSeats']),
      capacity: _toInt(json['capacity'], fallback: 44),
      status: (json['status'] ?? 'Announced').toString(),
      isFlagged: json['isFlagged'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'routeId': routeId,
      'origin': origin,
      'destination': destination,
      'originStation': {'name': originStationName, 'city': origin},
      'destinationStation': {'name': destinationStationName, 'city': destination},
      'departureTime': plannedDeparture?.toIso8601String() ?? departureTime,
      'plannedDeparture': plannedDeparture?.toIso8601String(),
      'distanceKm': distanceKm,
      'plateNo': plateNo,
      'fareEtb': fareEtb,
      'availableSeats': availableSeats,
      'capacity': capacity,
      'status': status,
      'isFlagged': isFlagged,
    };
  }
}

/// Demand-signal trip request returned by `POST` / `GET /api/passengers/trip-requests`.
class TripRequestModel {
  final String id;
  final String routeId;
  final DateTime? requestedDate;
  final String? timeWindowKey;
  final String? timeWindowLabel;
  final int seatsRequested;
  final String status;
  final String origin;
  final String destination;

  const TripRequestModel({
    required this.id,
    required this.routeId,
    this.requestedDate,
    this.timeWindowKey,
    this.timeWindowLabel,
    required this.seatsRequested,
    this.status = 'Open',
    this.origin = '',
    this.destination = '',
  });

  factory TripRequestModel.fromJson(Map<String, dynamic> json) {
    final route = json['route'] as Map?;
    final originStation = route?['originStation'] as Map?;
    final destStation = route?['destinationStation'] as Map?;
    final timeWindow = json['timeWindow'] as Map?;
    return TripRequestModel(
      id: (json['id'] ?? '').toString(),
      routeId: (json['routeId'] ?? '').toString(),
      requestedDate: DateTime.tryParse((json['requestedDate'] ?? '').toString()),
      timeWindowKey: timeWindow?['key']?.toString(),
      timeWindowLabel: timeWindow?['label']?.toString(),
      seatsRequested: _toInt(json['seatsRequested'], fallback: 1),
      status: (json['status'] ?? 'Open').toString(),
      origin: (json['origin'] ?? originStation?['city'] ?? '').toString(),
      destination:
          (json['destination'] ?? destStation?['city'] ?? '').toString(),
    );
  }
}

/// Aggregated anonymized demand bucket returned by `GET /api/passengers/demand`.
class DemandSummaryModel {
  final String routeId;
  final String origin;
  final String destination;
  final String originStationName;
  final String destinationStationName;
  final int fareEtb;
  final String dateEat;
  final String timeWindowKey;
  final String timeWindowLabel;
  final int requestCount;
  final int totalSeatsRequested;

  const DemandSummaryModel({
    required this.routeId,
    required this.origin,
    required this.destination,
    this.originStationName = '',
    this.destinationStationName = '',
    this.fareEtb = 0,
    required this.dateEat,
    required this.timeWindowKey,
    required this.timeWindowLabel,
    required this.requestCount,
    required this.totalSeatsRequested,
  });

  factory DemandSummaryModel.fromJson(Map<String, dynamic> json) {
    final originStation = json['originStation'] as Map?;
    final destStation = json['destinationStation'] as Map?;
    final timeWindow = json['timeWindow'] as Map?;
    return DemandSummaryModel(
      routeId: (json['routeId'] ?? '').toString(),
      origin: (json['origin'] ?? originStation?['city'] ?? '').toString(),
      destination:
          (json['destination'] ?? destStation?['city'] ?? '').toString(),
      originStationName: (originStation?['name'] ?? '').toString(),
      destinationStationName: (destStation?['name'] ?? '').toString(),
      fareEtb: _toInt(json['fareEtb']),
      dateEat: (json['dateEat'] ?? '').toString(),
      timeWindowKey: (timeWindow?['key'] ?? '').toString(),
      timeWindowLabel: (timeWindow?['label'] ?? '').toString(),
      requestCount: _toInt(json['requestCount']),
      totalSeatsRequested: _toInt(json['totalSeatsRequested']),
    );
  }
}

/// FIFO demand-match notification returned by `GET /api/passengers/notifications`.
class DemandNotificationModel {
  final String id;
  final String tripId;
  final String origin;
  final String destination;
  final String dateEat;
  final String timeWindowLabel;
  final int fareEtb;
  final int fifoPosition;
  final int seatsRequested;
  final String message;
  final DateTime? sentAt;

  const DemandNotificationModel({
    required this.id,
    required this.tripId,
    required this.origin,
    required this.destination,
    required this.dateEat,
    this.timeWindowLabel = '',
    this.fareEtb = 0,
    required this.fifoPosition,
    this.seatsRequested = 1,
    required this.message,
    this.sentAt,
  });

  factory DemandNotificationModel.fromJson(Map<String, dynamic> json) {
    final tw = json['timeWindow'] as Map?;
    return DemandNotificationModel(
      id: (json['id'] ?? '').toString(),
      tripId: (json['tripId'] ?? '').toString(),
      origin: (json['origin'] ?? '').toString(),
      destination: (json['destination'] ?? '').toString(),
      dateEat: (json['dateEat'] ?? '').toString(),
      timeWindowLabel: (tw?['label'] ?? '').toString(),
      fareEtb: _toInt(json['fareEtb']),
      fifoPosition: _toInt(json['fifoPosition']),
      seatsRequested: _toInt(json['seatsRequested'], fallback: 1),
      message: (json['message'] ?? '').toString(),
      sentAt: DateTime.tryParse((json['sentAt'] ?? '').toString()),
    );
  }
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.round() ?? fallback;
  return fallback;
}
