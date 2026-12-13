import 'package:flutter/material.dart';
import '../models/reservation_model.dart';

class MyTicketsScreen extends StatelessWidget {
  final List<ReservationModel> tickets;

  const MyTicketsScreen({super.key, required this.tickets});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tickets.length,
      itemBuilder: (context, index) {
        final t = tickets[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            title: Text(t.route, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Code: ${t.bookingCode} • Seat S${t.seatNo} • ${t.departureTime}'),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                t.status,
                style: const TextStyle(color: Color(0xFF166534), fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
          ),
        );
      },
    );
  }
}
