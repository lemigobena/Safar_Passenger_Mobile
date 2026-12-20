/// Seat state returned by `GET /api/trips/:id/seats`.
enum SeatAvailability {
  available,
  locked,
  booked;

  static SeatAvailability fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'locked':
        return SeatAvailability.locked;
      case 'booked':
      case 'occupied':
      case 'confirmed':
        return SeatAvailability.booked;
      default:
        return SeatAvailability.available;
    }
  }
}

/// Single seat entry inside a `2+2` bus seat map.
class SeatModel {
  final int seatNo;
  final SeatAvailability status;
  final DateTime? lockedUntil;
  final bool isMine;

  const SeatModel({
    required this.seatNo,
    required this.status,
    this.lockedUntil,
    this.isMine = false,
  });

  factory SeatModel.fromJson(Map<String, dynamic> json) {
    final rawLock = json['lockedUntil']?.toString();
    return SeatModel(
      seatNo: _toInt(json['seatNo']),
      status: SeatAvailability.fromString(json['status']?.toString()),
      lockedUntil: rawLock != null ? DateTime.tryParse(rawLock) : null,
      isMine: json['isMine'] == true,
    );
  }
}

/// Full seat map payload from `GET /api/trips/:id/seats`.
class SeatMapResult {
  final String tripId;
  final int seatCapacity;
  final int availableSeats;
  final int lockedSeats;
  final int bookedSeats;
  final List<SeatModel> seats;

  const SeatMapResult({
    required this.tripId,
    required this.seatCapacity,
    required this.availableSeats,
    required this.lockedSeats,
    required this.bookedSeats,
    required this.seats,
  });

  factory SeatMapResult.fromJson(Map<String, dynamic> json) {
    final trip = json['trip'] as Map?;
    final rawSeats = json['seats'] is List ? json['seats'] as List : const [];
    final seats = rawSeats
        .whereType<Map>()
        .map((e) => SeatModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return SeatMapResult(
      tripId: (trip?['id'] ?? json['tripId'] ?? '').toString(),
      seatCapacity: _toInt(json['seatCapacity'], fallback: seats.length),
      availableSeats: _toInt(json['availableSeats']),
      lockedSeats: _toInt(json['lockedSeats']),
      bookedSeats: _toInt(json['bookedSeats']),
      seats: seats,
    );
  }
}

/// Active 10-minute seat hold created by `POST /api/reservations/hold`.
class HoldResult {
  final String reservationId;
  final String bookingCode;
  final String tripId;
  final int seatNo;
  final DateTime lockedUntil;
  final int amountEtb;
  final String status;

  const HoldResult({
    required this.reservationId,
    required this.bookingCode,
    required this.tripId,
    required this.seatNo,
    required this.lockedUntil,
    required this.amountEtb,
    this.status = 'Locked',
  });

  factory HoldResult.fromJson(Map<String, dynamic> json, {int fallbackFare = 0}) {
    final res = json['reservation'] is Map
        ? Map<String, dynamic>.from(json['reservation'] as Map)
        : json;
    final lockedRaw = res['lockedUntil']?.toString();
    return HoldResult(
      reservationId: (res['id'] ?? res['reservationId'] ?? '').toString(),
      bookingCode: (res['bookingCode'] ?? '').toString(),
      tripId: (res['tripId'] ?? '').toString(),
      seatNo: _toInt(res['seatNo']),
      lockedUntil: (lockedRaw != null ? DateTime.tryParse(lockedRaw) : null) ??
          DateTime.now().add(const Duration(minutes: 10)),
      amountEtb: _toInt(
        res['amountEtb'] ?? res['fareEtb'] ?? res['amount'],
        fallback: fallbackFare,
      ),
      status: (res['status'] ?? 'Locked').toString(),
    );
  }
}

/// Ticket / reservation model matching `GET /api/passengers/tickets`.
class ReservationModel {
  final String id;
  final String tripId;
  final String bookingCode;
  final String route;
  final String origin;
  final String destination;
  final String departureTime;
  final String plateNo;
  final int seatNo;
  final int amountEtb;
  final String status;
  final String? paymentStatus;
  final DateTime? lockedUntil;
  final String? qrToken;
  final String? qrPayload;
  final String? qrSignature;
  final DateTime? createdAt;

  const ReservationModel({
    this.id = '',
    this.tripId = '',
    required this.bookingCode,
    required this.route,
    this.origin = '',
    this.destination = '',
    required this.departureTime,
    this.plateNo = '',
    required this.seatNo,
    required this.amountEtb,
    required this.status,
    this.paymentStatus,
    this.lockedUntil,
    this.qrToken,
    this.qrPayload,
    this.qrSignature,
    this.createdAt,
  });

  bool get isConfirmed =>
      status.toLowerCase() == 'confirmed' || status.toLowerCase() == 'paid';

  bool get isCancelled =>
      status.toLowerCase() == 'cancelled' || status.toLowerCase() == 'canceled';

  factory ReservationModel.fromJson(Map<String, dynamic> json) {
    final trip = json['trip'] as Map?;
    final qr = json['qr'] as Map?;
    final origin = (json['origin'] ?? trip?['origin'] ?? '').toString();
    final destination =
        (json['destination'] ?? trip?['destination'] ?? '').toString();
    final routeLabel = (json['route'] ??
            (origin.isNotEmpty && destination.isNotEmpty
                ? '$origin → $destination'
                : 'Safar Trip'))
        .toString();

    final rawDepart =
        (json['departureTime'] ?? trip?['plannedDeparture'] ?? '').toString();
    final parsedDepart = DateTime.tryParse(rawDepart)?.toLocal();
    final departDisplay = parsedDepart != null
        ? '${parsedDepart.hour.toString().padLeft(2, '0')}:${parsedDepart.minute.toString().padLeft(2, '0')}'
        : rawDepart;

    return ReservationModel(
      id: (json['id'] ?? json['reservationId'] ?? '').toString(),
      tripId: (json['tripId'] ?? trip?['id'] ?? '').toString(),
      bookingCode: (json['bookingCode'] ?? '').toString(),
      route: routeLabel,
      origin: origin,
      destination: destination,
      departureTime: departDisplay,
      plateNo: (json['plateNo'] ?? trip?['plateNo'] ?? '').toString(),
      seatNo: _toInt(json['seatNo']),
      amountEtb: _toInt(
        json['amountEtb'] ?? json['fareEtb'] ?? trip?['fareEtb'] ?? json['amount'],
      ),
      status: (json['status'] ?? 'Confirmed').toString(),
      paymentStatus: json['paymentStatus']?.toString(),
      lockedUntil: DateTime.tryParse((json['lockedUntil'] ?? '').toString()),
      qrToken: qr?['token']?.toString() ?? json['qrToken']?.toString(),
      qrPayload: qr?['payload'] is String
          ? qr!['payload'] as String
          : json['qrPayload']?.toString(),
      qrSignature: qr?['signature']?.toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tripId': tripId,
      'bookingCode': bookingCode,
      'route': route,
      'origin': origin,
      'destination': destination,
      'departureTime': departureTime,
      'plateNo': plateNo,
      'seatNo': seatNo,
      'amountEtb': amountEtb,
      'status': status,
      'paymentStatus': paymentStatus,
      'lockedUntil': lockedUntil?.toIso8601String(),
      'qr': qrToken != null
          ? {
              'token': qrToken,
              'payload': qrPayload,
              'signature': qrSignature,
            }
          : null,
      'createdAt': createdAt?.toIso8601String(),
    };
  }
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.round() ?? fallback;
  }
  return fallback;
}
