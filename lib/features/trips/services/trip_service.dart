import '../models/trip_model.dart';

class TripService {
  static const List<TripModel> mockTrips = [
    TripModel(
      id: 'TRP-2026-081',
      origin: 'Addis Ababa',
      destination: 'Hawassa',
      departureTime: '08:30 AM',
      plateNo: 'AA-3-48210',
      fareEtb: 650,
      availableSeats: 6,
      capacity: 44,
      status: 'Boarding',
    ),
    TripModel(
      id: 'TRP-2026-082',
      origin: 'Addis Ababa',
      destination: 'Bahir Dar',
      departureTime: '09:00 AM',
      plateNo: 'OR-3-19044',
      fareEtb: 1200,
      availableSeats: 11,
      capacity: 45,
      status: 'Announced',
    ),
    TripModel(
      id: 'TRP-2026-083',
      origin: 'Addis Ababa',
      destination: 'Adama',
      departureTime: '09:45 AM',
      plateNo: 'OR-2-77412',
      fareEtb: 220,
      availableSeats: 6,
      capacity: 15,
      status: 'Boarding',
    ),
  ];
}
