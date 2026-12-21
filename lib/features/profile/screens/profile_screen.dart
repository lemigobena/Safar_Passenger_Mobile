import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/widgets/empty_retry_view.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/ussd_offline_banner.dart';
import '../../auth/screens/register_screen.dart';
import '../../auth/services/auth_service.dart';
import '../../payments/services/payment_service.dart';
import '../../reservations/models/reservation_model.dart';

/// `Profile & Trip History` screen (`FE-143`), composed strictly from the
/// Safar v2 design system (`TopBar`, `LanguageSelectorCards` from `02`,
/// white cards, `StatusBadge`, `UssdOfflineBanner`, outlined red `Logout`).
class ProfileScreen extends StatefulWidget {
  final UserModel user;
  final LocaleController localeController;
  final List<ReservationModel> historyTickets;
  final List<RefundItem> refunds;
  final AuthService? authService;
  final ValueChanged<UserModel> onUserUpdated;
  final ValueChanged<ReservationModel> onOpenTicket;
  final VoidCallback onDialUssd;
  final VoidCallback onLogout;
  final Future<void> Function()? onRefresh;

  const ProfileScreen({
    super.key,
    required this.user,
    required this.localeController,
    required this.historyTickets,
    this.refunds = const [],
    this.authService,
    required this.onUserUpdated,
    required this.onOpenTicket,
    required this.onDialUssd,
    required this.onLogout,
    this.onRefresh,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _saving = false;

  Future<void> _updateLanguage(AppLocale next) async {
    await widget.localeController.setLocale(next);
    final service = widget.authService;
    if (service == null) return;
    try {
      final updated = await service.updateProfile(preferredLang: next.code);
      if (mounted) widget.onUserUpdated(updated);
    } on ApiException {
      // Locale still switches locally; retry sync on next online edit.
    }
  }

  Future<void> _showEditNameSheet() async {
    final s = widget.localeController.strings;
    final ctrl = TextEditingController(text: widget.user.name);
    final savedName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final inset = MediaQuery.of(ctx).viewInsets.bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + inset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.editProfile,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.inkPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: s.fullName,
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: s.save,
                  onPressed: () {
                    final trimmed = ctrl.text.trim();
                    if (trimmed.length >= 2) {
                      Navigator.of(ctx).pop(trimmed);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
    ctrl.dispose();

    if (savedName == null || savedName == widget.user.name || !mounted) return;
    final sAfter = widget.localeController.strings;
    final service = widget.authService;
    if (service == null) {
      widget.onUserUpdated(widget.user.copyWith(name: savedName));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sAfter.profileSaved)),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final updated = await service.updateProfile(
        name: savedName,
        preferredLang: widget.localeController.locale.code,
      );
      if (!mounted) return;
      widget.onUserUpdated(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sAfter.profileSaved)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showRetrySheet(
        context: context,
        title: sAfter.editProfile,
        message: e.message,
        retryLabel: sAfter.retry,
        cancelLabel: sAfter.cancel,
        onRetry: _showEditNameSheet,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  RefundItem? _findRefundFor(ReservationModel ticket) {
    for (final r in widget.refunds) {
      if (r.bookingCode == ticket.bookingCode) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final s = widget.localeController.strings;
        final locale = widget.localeController.locale;

        final list = ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            // Passenger identity card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: const BoxDecoration(
                        color: AppTheme.primaryTeal,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        widget.user.initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.user.phone,
                            style: AppTheme.tabular(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: s.editProfile,
                      onPressed: _saving ? null : _showEditNameSheet,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.primaryTeal,
                              ),
                            )
                          : const Icon(
                              Icons.edit_outlined,
                              color: AppTheme.primaryTeal,
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              s.appLanguage,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkPrimary,
              ),
            ),
            const SizedBox(height: 10),
            LanguageSelectorCards(
              activeLocale: locale,
              onChanged: _updateLanguage,
            ),
            const SizedBox(height: 18),
            UssdOfflineBanner(
              text: s.offlineDialUssdCompact,
              onTap: widget.onDialUssd,
            ),
            const SizedBox(height: 22),
            Text(
              s.tripHistory,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (widget.historyTickets.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: EmptyRetryView(
                    icon: Icons.history_rounded,
                    title: s.noTripHistory,
                  ),
                ),
              )
            else
              ...widget.historyTickets.map((ticket) {
                final refund = _findRefundFor(ticket);
                final isCancelled = ticket.isCancelled || refund != null;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: InkWell(
                      onTap: () => widget.onOpenTicket(ticket),
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ticket.route,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.inkPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge(
                                  label: isCancelled
                                      ? s.statusCancelled
                                      : (ticket.isConfirmed
                                          ? s.statusPaid
                                          : s.statusDeparted),
                                  kind: isCancelled
                                      ? SafarBadgeKind.cancelled
                                      : (ticket.isConfirmed
                                          ? SafarBadgeKind.paid
                                          : SafarBadgeKind.departed),
                                  showDot: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${ticket.bookingCode} · S${ticket.seatNo} · ${ticket.departureTime}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.tabular(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.inkSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  s.fareText(ticket.amountEtb),
                                  style: AppTheme.tabular(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryTeal,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 20),
            PrimaryButton(
              label: s.logout,
              variant: SafarButtonVariant.dangerOutlined,
              icon: Icons.logout_rounded,
              onPressed: widget.onLogout,
            ),
          ],
        );

        final refresh = widget.onRefresh;
        if (refresh == null) return list;
        return RefreshIndicator(
          color: AppTheme.primaryTeal,
          onRefresh: refresh,
          child: list,
        );
      },
    );
  }
}
