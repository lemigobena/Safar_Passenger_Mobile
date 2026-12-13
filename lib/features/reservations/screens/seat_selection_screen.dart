import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../trips/models/trip_model.dart';

class SeatSelectionScreen extends StatefulWidget {
  final TripModel trip;
  final void Function(int seatNo) onConfirm;

  const SeatSelectionScreen({super.key, required this.trip, required this.onConfirm});

  @override
  State<SeatSelectionScreen> createState() => _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends State<SeatSelectionScreen> {
  int? _selectedSeat;
  String _provider = 'Telebirr';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.trip.origin} → ${widget.trip.destination}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('1. Choose Seat (10-minute Mobile Money lock)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.4,
                ),
                itemCount: 20,
                itemBuilder: (context, index) {
                  final seatNo = index + 1;
                  final occupied = seatNo <= 8;
                  final locked = seatNo == 9;
                  final selected = _selectedSeat == seatNo;

                  Color bg = Colors.white;
                  Color fg = AppTheme.inkPrimary;
                  if (occupied) {
                    bg = const Color(0xFFE2E8F0);
                    fg = const Color(0xFF64748B);
                  } else if (locked) {
                    bg = const Color(0xFFFEF3C7);
                    fg = const Color(0xFF92400E);
                  } else if (selected) {
                    bg = AppTheme.primaryTeal;
                    fg = Colors.white;
                  }

                  return InkWell(
                    onTap: (occupied || locked) ? null : () => setState(() => _selectedSeat = seatNo),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.borderSlate),
                      ),
                      child: Text('S$seatNo', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                    ),
                  );
                },
              ),
            ),
            const Text('2. Digital Checkout (Pay-at-Station Disabled)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _provider,
              items: const [
                DropdownMenuItem(value: 'Telebirr', child: Text('Telebirr Mobile Money')),
                DropdownMenuItem(value: 'CBE Birr', child: Text('CBE Birr')),
              ],
              onChanged: (v) => setState(() => _provider = v ?? 'Telebirr'),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentAmber),
              onPressed: _selectedSeat == null
                  ? null
                  : () {
                      widget.onConfirm(_selectedSeat!);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Seat S$_selectedSeat paid via $_provider!')),
                      );
                    },
              child: Text(
                _selectedSeat == null
                    ? 'Select a seat to pay ${widget.trip.fareEtb} ETB'
                    : 'Pay ${widget.trip.fareEtb} ETB with $_provider',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
