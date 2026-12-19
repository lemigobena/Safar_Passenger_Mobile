import 'package:flutter/material.dart';

import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/safar_top_bar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/ussd_offline_banner.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';
import '../widgets/ussd_fallback_sheet.dart';

/// Supporting Trip Details screen reached from `03 Search Trips`.
class TripDetailsScreen extends StatelessWidget {
  final TripModel trip;
  final LocaleController localeController;
  final VoidCallback onSelectSeat;
  final TripService? tripService;

  const TripDetailsScreen({
    super.key,
    required this.trip,
    required this.localeController,
    required this.onSelectSeat,
    this.tripService,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) {
        final s = localeController.strings;
        final locale = localeController.locale;
        final isLow = trip.isLowSeats;
        final arrival = trip.estimatedArrivalClock;
        final duration = trip.estimatedDurationLabel;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: SafarTopBar(
            showBack: true,
            title: s.tripDetailsTitle,
            activeLocale: locale,
            onLocaleChanged: localeController.setLocale,
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                StatusBadge(
                                  label: trip.status == 'Boarding'
                                      ? s.statusBoarding
                                      : trip.status == 'Departed'
                                          ? s.statusDeparted
                                          : s.statusAnnounced,
                                  kind: isLow
                                      ? SafarBadgeKind.boardingLowSeat
                                      : (trip.status == 'Departed'
                                          ? SafarBadgeKind.departed
                                          : SafarBadgeKind.boarding),
                                ),
                                Text(
                                  s.fareText(trip.fareEtb),
                                  style: AppTheme.tabular(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryTeal,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '${trip.origin} → ${trip.destination}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${trip.originSubtitle} → ${trip.destinationSubtitle}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppTheme.inkSecondary,
                              ),
                            ),
                            const Divider(height: 28),
                            _DetailRow(
                              label: s.departLabel,
                              value: arrival != null
                                  ? '${trip.displayDepartureClock} → $arrival${duration != null ? ' ($duration)' : ''}'
                                  : trip.displayDepartureClock,
                            ),
                            const SizedBox(height: 12),
                            _DetailRow(
                              label: s.plateLabel,
                              value: trip.plateNo,
                            ),
                            const SizedBox(height: 12),
                            _DetailRow(
                              label: 'Vehicle',
                              value: '${trip.vehicleLabel} · ${trip.capacity} seats',
                            ),
                            const SizedBox(height: 12),
                            _DetailRow(
                              label: 'Available',
                              value: s.seatsLeft(trip.availableSeats),
                              valueColor:
                                  isLow ? AppTheme.amberInk : AppTheme.primaryTeal,
                            ),
                            if (trip.distanceKm != null) ...[
                              const SizedBox(height: 12),
                              _DetailRow(
                                label: 'Distance',
                                value: '${trip.distanceKm} km',
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    UssdOfflineBanner(
                      text: s.offlineDialUssdCompact,
                      onTap: () => showUssdFallbackSheet(
                        context: context,
                        strings: s,
                        tripService: tripService,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.verified_user_outlined,
                              color: AppTheme.primaryTeal,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${s.officialMolFares}. ${s.mobileMoneyOnly}.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.inkSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: const BoxDecoration(
                  color: AppTheme.surface,
                  border: Border(top: BorderSide(color: AppTheme.borderSlate)),
                ),
                child: SafeArea(
                  top: false,
                  child: PrimaryButton(
                    label: s.selectSeatCta,
                    icon: Icons.event_seat_outlined,
                    onPressed: trip.availableSeats > 0 ? onSelectSeat : null,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor = AppTheme.inkPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.tabular(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
