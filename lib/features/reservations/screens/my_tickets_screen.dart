import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_retry_view.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/ussd_offline_banner.dart';
import '../models/reservation_model.dart';
import '../services/reservation_service.dart';
import 'offline_ticket_view.dart';

/// `Passenger / 06 My Tickets & QR` with notched boarding-pass card,
/// scannable QR code (`qr_flutter`), `Confirmed`/`All` filter, offline
/// fallback (`08`), and `Cancel Trip` action linking to `11`.
class MyTicketsScreen extends StatefulWidget {
  final List<ReservationModel> tickets;
  final ReservationService? reservationService;
  final LocaleController? localeController;
  final ValueChanged<ReservationModel>? onCancelTicket;
  final VoidCallback? onDialUssd;
  final bool forceOfflinePreview;

  const MyTicketsScreen({
    super.key,
    required this.tickets,
    this.reservationService,
    this.localeController,
    this.onCancelTicket,
    this.onDialUssd,
    this.forceOfflinePreview = false,
  });

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  late final LocaleController _fallbackLocale = LocaleController();
  LocaleController get _localeCtrl => widget.localeController ?? _fallbackLocale;

  bool _onlyConfirmed = true;
  bool _loading = false;
  bool _isOffline = false;
  DateTime? _syncedAt;
  List<ReservationModel>? _remoteTickets;

  @override
  void initState() {
    super.initState();
    _isOffline = widget.forceOfflinePreview;
    if (widget.reservationService != null) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final service = widget.reservationService;
    if (service == null) return;
    setState(() => _loading = _remoteTickets == null);
    try {
      final res = await service.fetchMyTickets(status: 'all');
      if (!mounted) return;
      setState(() {
        _remoteTickets = res.tickets;
        _isOffline = res.isOffline;
        _syncedAt = res.syncedAt;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String _formatSync(DateTime? dt) {
    if (dt == null) return '--:--';
    final l = dt.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _localeCtrl,
      builder: (context, _) {
        final s = _localeCtrl.strings;
        final source = _remoteTickets ?? widget.tickets;
        final filtered = _onlyConfirmed
            ? source.where((t) => t.isConfirmed).toList()
            : source;

        if (_isOffline && filtered.isNotEmpty) {
          return OfflineTicketView(
            ticket: filtered.first,
            syncedAtLabel: _formatSync(_syncedAt),
            strings: s,
            onDialUssd: widget.onDialUssd ?? () {},
            onRetry: _refresh,
          );
        }

        return RefreshIndicator(
          color: AppTheme.primaryTeal,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (_isOffline) ...[
                UssdOfflineBanner(
                  variant: UssdBannerVariant.amberSync,
                  text: s.offlineSynced(_formatSync(_syncedAt)),
                  trailingText: s.cachedLabel,
                  onTap: _refresh,
                ),
                const SizedBox(height: 12),
              ],
              if (source.length > 1) ...[
                Row(
                  children: [
                    _FilterPill(
                      label: s.filterConfirmed,
                      selected: _onlyConfirmed,
                      onTap: () => setState(() => _onlyConfirmed = true),
                    ),
                    const SizedBox(width: 8),
                    _FilterPill(
                      label: s.filterAll,
                      selected: !_onlyConfirmed,
                      onTap: () => setState(() => _onlyConfirmed = false),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (_loading && source.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: LoadingIndicator(message: s.loading),
                )
              else if (filtered.isEmpty)
                EmptyRetryView(
                  icon: Icons.confirmation_number_outlined,
                  title: s.noTicketsYet,
                )
              else
                ...filtered.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: BoardingPassCard(
                      ticket: t,
                      strings: s,
                      onCancel: widget.onCancelTicket != null && !t.isCancelled
                          ? () => widget.onCancelTicket!(t)
                          : null,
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

/// Notched boarding-pass ticket card matching Figma `06 My Tickets & QR`.
class BoardingPassCard extends StatelessWidget {
  final ReservationModel ticket;
  final AppStrings strings;
  final VoidCallback? onCancel;

  const BoardingPassCard({
    super.key,
    required this.ticket,
    required this.strings,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final headerTitle = ticket.origin.isNotEmpty && ticket.destination.isNotEmpty
        ? '${ticket.origin.toUpperCase()} → ${ticket.destination.toUpperCase()}'
        : ticket.route.toUpperCase();
    final qrData = (ticket.qrToken != null && ticket.qrToken!.isNotEmpty)
        ? ticket.qrToken!
        : 'SAFAR:${ticket.bookingCode}:S${ticket.seatNo}';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          children: [
            // Solid Teal Header
            Container(
              color: ticket.isCancelled
                  ? AppTheme.dangerInk
                  : AppTheme.primaryTeal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      headerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: ticket.isCancelled
                        ? strings.statusCancelled
                        : strings.statusPaid,
                    kind: ticket.isCancelled
                        ? SafarBadgeKind.cancelled
                        : SafarBadgeKind.paid,
                    showDot: true,
                    onDarkSurface: !ticket.isCancelled,
                  ),
                ],
              ),
            ),
            // QR & Booking code
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderSlate),
                    ),
                    child: QrImageView(
                      data: qrData,
                      size: 168,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: AppTheme.inkPrimary,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: AppTheme.inkPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SelectableText(
                    ticket.bookingCode,
                    style: AppTheme.tabular(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkPrimary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
            // Dashed perforation with circular side notches
            const _PerforatedDivider(),
            // 3-column metadata strip
            Container(
              color: AppTheme.canvasBg,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _TicketMetaCol(
                      label: strings.departLabel,
                      value: ticket.departureTime,
                    ),
                  ),
                  Expanded(
                    child: _TicketMetaCol(
                      label: strings.seatLabel,
                      value: 'S${ticket.seatNo}',
                      valueColor: AppTheme.primaryTeal,
                    ),
                  ),
                  Expanded(
                    child: _TicketMetaCol(
                      label: strings.plateLabel,
                      value: ticket.plateNo.isNotEmpty ? ticket.plateNo : '—',
                    ),
                  ),
                ],
              ),
            ),
            // Bottom row: Offline Ready + Cancel Trip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                border: Border(top: BorderSide(color: AppTheme.borderSlate)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: AppTheme.primaryTeal,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      strings.offlineReady,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryTeal,
                      ),
                    ),
                  ),
                  if (onCancel != null)
                    OutlinedButton(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.dangerInk,
                        side: const BorderSide(color: AppTheme.dangerBg, width: 1.5),
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        strings.cancelTrip,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketMetaCol extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _TicketMetaCol({
    required this.label,
    required this.value,
    this.valueColor = AppTheme.inkPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppTheme.inkSecondary,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.tabular(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _PerforatedDivider extends StatelessWidget {
  const _PerforatedDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: CustomPaint(
              size: const Size(double.infinity, 2),
              painter: const _DashPainter(),
            ),
          ),
          Positioned(
            left: -10,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: AppTheme.canvasBg,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderSlate),
              ),
            ),
          ),
          Positioned(
            right: -10,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: AppTheme.canvasBg,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderSlate),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.borderSlate
      ..strokeWidth = 1.6;
    const dash = 6.0;
    const gap = 5.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 1), Offset(x + dash, 1), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryTeal : AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          border: Border.all(
            color: selected ? AppTheme.primaryTeal : AppTheme.borderSlate,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppTheme.inkSecondary,
          ),
        ),
      ),
    );
  }
}
