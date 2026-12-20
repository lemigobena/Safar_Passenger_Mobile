import 'package:flutter/material.dart';

import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/safar_top_bar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../payments/services/payment_service.dart';
import '../models/reservation_model.dart';

/// `Passenger / 11 Cancellation & Refund` screen with 3-step vertical stepper
/// synced with `GET /api/payments/refunds`.
class CancellationRefundScreen extends StatelessWidget {
  final ReservationModel ticket;
  final RefundItem? refund;
  final LocaleController localeController;

  const CancellationRefundScreen({
    super.key,
    required this.ticket,
    required this.localeController,
    this.refund,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) {
        final s = localeController.strings;
        final locale = localeController.locale;
        final isCompleted = refund?.isCompleted ?? false;
        final formattedAmount = (refund?.amountEtb ?? ticket.amountEtb.toDouble())
            .toStringAsFixed(2);

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: SafarTopBar(
            showBack: true,
            title: ticket.bookingCode,
            activeLocale: locale,
            onLocaleChanged: localeController.setLocale,
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Cancelled summary card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusBadge(
                              label: s.statusCancelled,
                              kind: SafarBadgeKind.cancelled,
                              showDot: true,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              ticket.bookingCode,
                              style: AppTheme.tabular(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.inkPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        s.fareText(ticket.amountEtb),
                        style: AppTheme.tabular(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryTeal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // 3-step vertical refund stepper
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
                  child: Column(
                    children: [
                      _RefundStepRow(
                        state: _StepVisualState.done,
                        title: s.seatReleasedStep,
                        subtitle: s.seatUnlockedDetail(ticket.seatNo),
                        subtitleColor: AppTheme.successInk,
                        showConnector: true,
                        connectorActive: true,
                      ),
                      _RefundStepRow(
                        state: isCompleted
                            ? _StepVisualState.done
                            : _StepVisualState.pending,
                        title: s.refundPendingStep,
                        subtitle: '$formattedAmount ${s.currencyEtb}',
                        subtitleColor: isCompleted
                            ? AppTheme.successInk
                            : AppTheme.amberInk,
                        showConnector: true,
                        connectorActive: isCompleted,
                      ),
                      _RefundStepRow(
                        state: isCompleted
                            ? _StepVisualState.done
                            : _StepVisualState.upcoming,
                        title: s.refundCompletedStep,
                        showConnector: false,
                        connectorActive: false,
                      ),
                    ],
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

enum _StepVisualState { done, pending, upcoming }

class _RefundStepRow extends StatelessWidget {
  final _StepVisualState state;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final bool showConnector;
  final bool connectorActive;

  const _RefundStepRow({
    required this.state,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    required this.showConnector,
    required this.connectorActive,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, border, icon, iconColor) = switch (state) {
      _StepVisualState.done => (
          AppTheme.successBg,
          AppTheme.successInk.withValues(alpha: 0.45),
          Icons.check_rounded,
          AppTheme.successInk,
        ),
      _StepVisualState.pending => (
          AppTheme.amberSoft,
          AppTheme.amberBorder,
          Icons.schedule_rounded,
          AppTheme.amberInk,
        ),
      _StepVisualState.upcoming => (
          AppTheme.surfaceMuted,
          AppTheme.borderStrong,
          Icons.radio_button_unchecked_rounded,
          AppTheme.inkSecondary,
        ),
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(color: border, width: 1.5),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            if (showConnector)
              Container(
                width: 2,
                height: 52,
                color: connectorActive
                    ? AppTheme.successInk.withValues(alpha: 0.5)
                    : AppTheme.borderSlate,
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: state == _StepVisualState.upcoming
                        ? AppTheme.inkSecondary
                        : AppTheme.inkPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: AppTheme.tabular(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: subtitleColor ?? AppTheme.inkSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
