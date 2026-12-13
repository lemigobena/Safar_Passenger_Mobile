import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/reservations/models/reservation_model.dart';
import 'features/reservations/screens/my_tickets_screen.dart';
import 'features/trips/screens/search_trips_screen.dart';

void main() {
  runApp(const SafarPassengerApp());
}

class SafarPassengerApp extends StatelessWidget {
  const SafarPassengerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SAFAR Passenger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const PassengerHomeShell(),
    );
  }
}

class PassengerHomeShell extends StatefulWidget {
  const PassengerHomeShell({super.key});

  @override
  State<PassengerHomeShell> createState() => _PassengerHomeShellState();
}

class _PassengerHomeShellState extends State<PassengerHomeShell> {
  int _tab = 0;
  String _lang = 'EN';
  final List<ReservationModel> _tickets = [
    const ReservationModel(
      bookingCode: 'SFR-2026-9142',
      route: 'Addis Ababa → Hawassa',
      departureTime: '08:30 AM',
      seatNo: 12,
      amountEtb: 650,
      status: 'Paid',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      SearchTripsScreen(
        onBooked: (route, seatNo, amountEtb) {
          setState(() {
            _tickets.insert(
              0,
              ReservationModel(
                bookingCode: 'SFR-2026-${1000 + _tickets.length}',
                route: route,
                departureTime: 'Today',
                seatNo: seatNo,
                amountEtb: amountEtb,
                status: 'Paid',
              ),
            );
            _tab = 1;
          });
        },
      ),
      MyTicketsScreen(tickets: _tickets),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('SAFAR Passenger'),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _lang = _lang == 'EN' ? 'AM' : _lang == 'AM' ? 'AO' : 'EN';
              });
            },
            child: Text(_lang, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.directions_bus_outlined), label: 'Trips'),
          NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), label: 'My Tickets'),
        ],
      ),
    );
  }
}
