import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/ussd_offline_banner.dart';
import '../models/reservation_model.dart';

/// `Passenger / 08 Offline Cache & *842#` view showing cached ticket pass
/// and large teal-outlined USSD booking card.
class OfflineTicketView extends StatelessWidget {
  final ReservationModel ticket;
  final String syncedAtLabel;
  final AppStrings strings;
  final VoidCallback onDialUssd;
  final VoidCallback? onRetry;

  const OfflineTicketView({
    super.key,
    required this.ticket,
    required this.syncedAtLabel,
    required this.strings,
    required this.onDialUssd,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        UssdOfflineBanner(
          variant: UssdBannerVariant.amberSync,
          text: strings.offlineSynced(syncedAtLabel),
          trailingText: strings.cachedLabel,
          onTap: onRetry,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ticket.bookingCode,
                        style: AppTheme.tabular(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryTeal,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label: strings.statusOfflinePass,
                      kind: SafarBadgeKind.offlinePass,
                      showDot: true,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  ticket.route,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.inkPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _PassChip('Seat S${ticket.seatNo}'),
                    _PassChip(ticket.departureTime),
                    _PassChip(strings.fareText(ticket.amountEtb)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.primaryTeal, width: 1.5),
          ),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.primaryTeal,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.call_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                strings.bookViaUssdTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.inkPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                strings.bookViaUssdSubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.inkSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 28),
              PrimaryButton(
                label: strings.dialUssdCta,
                icon: Icons.call_rounded,
                onPressed: onDialUssd,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PassChip extends StatelessWidget {
  final String text;

  const _PassChip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.canvasBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      child: Text(
        text,
        style: AppTheme.tabular(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.inkPrimary,
        ),
      ),
    );
  }
}
