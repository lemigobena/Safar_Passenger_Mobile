import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../models/trip_model.dart';

/// Visual timeline trip card matching Component Library v2 (`Card/TripTimeline`)
/// and Figma screen `03 Search Trips`.
class TripTimelineCard extends StatelessWidget {
  final TripModel trip;
  final AppStrings strings;
  final VoidCallback onTap;

  const TripTimelineCard({
    super.key,
    required this.trip,
    required this.strings,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLow = trip.isLowSeats;
    final statusColor = isLow
        ? AppTheme.amberInk
        : (trip.status == 'Departed'
            ? AppTheme.inkMuted
            : AppTheme.primaryTeal);

    final statusLabel = switch (trip.status) {
      'Boarding' => strings.statusBoarding,
      'Departed' => strings.statusDeparted,
      _ => strings.statusAnnounced,
    };

    final arrivalClock = trip.estimatedArrivalClock;
    final durationLabel = trip.estimatedDurationLabel;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                  Text(
                    strings.fareText(trip.fareEtb),
                    style: AppTheme.tabular(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    flex: 0,
                    child: Text(
                      trip.displayDepartureClock,
                      style: AppTheme.tabular(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.inkPrimary,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (durationLabel != null) ...[
                          Text(
                            durationLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppTheme.primaryTeal,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: CustomPaint(
                                size: const Size(double.infinity, 2),
                                painter: const _DashedLinePainter(
                                  color: AppTheme.borderStrong,
                                ),
                              ),
                            ),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.primaryTeal,
                                  width: 1.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    flex: 0,
                    child: Text(
                      arrivalClock ?? trip.destination,
                      style: arrivalClock != null
                          ? AppTheme.tabular(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.inkPrimary,
                              letterSpacing: -0.4,
                            )
                          : const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.inkPrimary,
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      trip.originSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.inkSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      trip.destinationSubtitle,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.inkSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    trip.isCoach
                        ? Icons.directions_bus_outlined
                        : Icons.airport_shuttle_outlined,
                    size: 16,
                    color: AppTheme.inkSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    trip.vehicleLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Icon(
                    Icons.event_seat_outlined,
                    size: 15,
                    color: isLow ? AppTheme.amberInk : AppTheme.inkSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      strings.seatsLeft(trip.availableSeats),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isLow ? AppTheme.amberInk : AppTheme.inkPrimary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.primaryTeal,
                    size: 20,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6;
    const dashWidth = 4.0;
    const dashSpace = 3.0;
    double x = 2;
    final y = size.height / 2;
    while (x < size.width - 2) {
      canvas.drawLine(Offset(x, y), Offset(x + dashWidth, y), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
