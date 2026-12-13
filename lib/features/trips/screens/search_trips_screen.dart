import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../trips/models/trip_model.dart';
import '../../trips/services/trip_service.dart';
import '../../reservations/screens/seat_selection_screen.dart';

class SearchTripsScreen extends StatefulWidget {
  final void Function(String route, int seatNo, int amountEtb) onBooked;

  const SearchTripsScreen({super.key, required this.onBooked});

  @override
  State<SearchTripsScreen> createState() => _SearchTripsScreenState();
}

class _SearchTripsScreenState extends State<SearchTripsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final trips = TripService.mockTrips.where((t) {
      final q = _query.trim().toLowerCase();
      return q.isEmpty ||
          t.destination.toLowerCase().contains(q) ||
          t.origin.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFFCD34D)),
          ),
          child: const Text(
            'Low connectivity? Dial *842# (EN / AM / AO) anytime for USSD booking.',
            style: TextStyle(color: Color(0xFF92400E), fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: InputDecoration(
            hintText: 'Search destination (e.g., Hawassa, Bahir Dar)',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 16),
        ...trips.map((TripModel trip) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${trip.origin} → ${trip.destination}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDBEAFE),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            trip.status,
                            style: const TextStyle(color: Color(0xFF1E40AF), fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('Departs ${trip.departureTime} • Plate ${trip.plateNo}'),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${trip.fareEtb} ETB',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.primaryTeal),
                        ),
                        SizedBox(
                          width: 150,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SeatSelectionScreen(
                                    trip: trip,
                                    onConfirm: (seatNo) {
                                      widget.onBooked(
                                        '${trip.origin} → ${trip.destination}',
                                        seatNo,
                                        trip.fareEtb,
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                            child: Text('Select (${trip.availableSeats} free)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}
