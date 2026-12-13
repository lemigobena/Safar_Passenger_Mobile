class TripModel {
  final String id;
  final String origin;
  final String destination;
  final String departureTime;
  final String plateNo;
  final int fareEtb;
  final int availableSeats;
  final int capacity;
  final String status;

  const TripModel({
    required this.id,
    required this.origin,
    required this.destination,
    required this.departureTime,
    required this.plateNo,
    required this.fareEtb,
    required this.availableSeats,
    required this.capacity,
    required this.status,
  });
}
