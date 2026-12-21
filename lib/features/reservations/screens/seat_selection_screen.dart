import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/safar_top_bar.dart';
import '../../trips/models/trip_model.dart';
import '../models/reservation_model.dart';
import '../services/reservation_service.dart';
import '../widgets/seat_conflict_view.dart';
import '../widgets/seat_tile.dart';

/// `Passenger / 04 Interactive Seat Map` with true `2+2` aisle layout,
/// `DateTime`-anchored 10-minute seat lock countdown, release action,
/// and `09 Seat Conflict & Retry` handling for `409` / `410`.
class SeatSelectionScreen extends StatefulWidget {
  final TripModel trip;
  final void Function(int seatNo)? onConfirm;
  final ValueChanged<HoldResult>? onProceedToCheckout;
  final ReservationService? reservationService;
  final LocaleController? localeController;
  final bool initialExpired;
  final int? initialConflictSeatNo;

  const SeatSelectionScreen({
    super.key,
    required this.trip,
    this.onConfirm,
    this.onProceedToCheckout,
    this.reservationService,
    this.localeController,
    this.initialExpired = false,
    this.initialConflictSeatNo,
  });

  @override
  State<SeatSelectionScreen> createState() => _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends State<SeatSelectionScreen> {
  late final LocaleController _fallbackLocale = LocaleController();
  LocaleController get _localeCtrl => widget.localeController ?? _fallbackLocale;

  Timer? _ticker;
  List<SeatModel> _seats = const [];
  bool _loadingSeats = true;
  bool _holding = false;
  String? _loadError;

  HoldResult? _activeHold;
  Duration _holdRemaining = Duration.zero;
  int? _conflictSeatNo;
  bool _conflictExpired = false;

  @override
  void initState() {
    super.initState();
    _conflictSeatNo = widget.initialConflictSeatNo;
    _conflictExpired = widget.initialExpired;
    _loadSeatMap();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _onTick();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _onTick() {
    final hold = _activeHold;
    if (hold != null) {
      final diff = hold.lockedUntil.difference(DateTime.now());
      if (diff.isNegative || diff == Duration.zero) {
        final expiredSeat = hold.seatNo;
        setState(() {
          _activeHold = null;
          _holdRemaining = Duration.zero;
          _conflictSeatNo = expiredSeat;
          _conflictExpired = true;
        });
        _loadSeatMap();
        return;
      }
      setState(() => _holdRemaining = diff);
    } else if (_seats.any((s) => s.status == SeatAvailability.locked)) {
      // Refresh visible countdowns on other passengers' locked seats.
      setState(() {});
    }
  }

  Future<void> _loadSeatMap() async {
    final service = widget.reservationService;
    if (service == null) {
      final mock = ReservationService.buildMockSeatMap(
        tripId: widget.trip.id,
        capacity: widget.trip.capacity >= 16 ? 16 : widget.trip.capacity,
      );
      setState(() {
        _seats = mock.seats;
        _loadingSeats = false;
        _loadError = null;
      });
      return;
    }

    setState(() {
      _loadingSeats = _seats.isEmpty;
      _loadError = null;
    });

    try {
      final map = await service.fetchSeatMap(widget.trip.id);
      if (!mounted) return;

      HoldResult? restoredHold = _activeHold;
      if (restoredHold == null) {
        final mine = map.seats.where(
          (s) => s.isMine && s.status == SeatAvailability.locked,
        );
        if (mine.isNotEmpty) {
          final seat = mine.first;
          // Try recovering the real reservationId/bookingCode from my tickets.
          try {
            final ticketsRes = await service.fetchMyTickets(status: 'all');
            final match = ticketsRes.tickets.where(
              (t) =>
                  t.tripId == widget.trip.id &&
                  t.seatNo == seat.seatNo &&
                  t.status.toLowerCase() == 'locked',
            );
            if (match.isNotEmpty) {
              final r = match.first;
              restoredHold = HoldResult(
                reservationId: r.id,
                bookingCode: r.bookingCode,
                tripId: widget.trip.id,
                seatNo: r.seatNo,
                lockedUntil: r.lockedUntil ??
                    seat.lockedUntil ??
                    DateTime.now().add(AppConfig.seatHoldDuration),
                amountEtb: widget.trip.fareEtb,
                status: r.status,
              );
            }
          } catch (_) {
            // Leave null if unable to recover reservation ID.
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _seats = map.seats;
        if (restoredHold != null && _activeHold == null) {
          _activeHold = restoredHold;
          final diff = restoredHold.lockedUntil.difference(DateTime.now());
          _holdRemaining = diff.isNegative ? Duration.zero : diff;
        }
        _loadingSeats = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingSeats = false;
        _loadError = e.message;
      });
    }
  }

  Future<void> _selectSeat(int seatNo) async {
    if (_holding) return;

    // Tapping the already-held seat toggles no-op; switching releases previous hold first.
    final previous = _activeHold;
    if (previous != null && previous.seatNo == seatNo) return;

    final service = widget.reservationService;
    if (service == null) {
      final until = DateTime.now().add(AppConfig.seatHoldDuration);
      setState(() {
        _conflictSeatNo = null;
        _conflictExpired = false;
        _activeHold = HoldResult(
          reservationId: 'MOCK-RES-$seatNo',
          bookingCode: 'SFR-MOCK$seatNo',
          tripId: widget.trip.id,
          seatNo: seatNo,
          lockedUntil: until,
          amountEtb: widget.trip.fareEtb,
        );
        _holdRemaining = AppConfig.seatHoldDuration;
      });
      return;
    }

    setState(() => _holding = true);
    try {
      if (previous != null) {
        try {
          await service.releaseHold(previous.reservationId);
        } catch (_) {
          // Safe to proceed even if previous hold already expired.
        }
      }

      final hold = await service.holdSeat(
        tripId: widget.trip.id,
        seatNo: seatNo,
        fallbackFare: widget.trip.fareEtb,
      );
      if (!mounted) return;
      setState(() {
        _conflictSeatNo = null;
        _conflictExpired = false;
        _activeHold = hold;
        _holdRemaining = hold.lockedUntil.difference(DateTime.now());
      });
      _loadSeatMap();
    } on ConflictException {
      if (!mounted) return;
      setState(() {
        _activeHold = null;
        _holdRemaining = Duration.zero;
        _conflictSeatNo = seatNo;
        _conflictExpired = false;
      });
      _loadSeatMap();
    } on GoneException {
      if (!mounted) return;
      setState(() {
        _activeHold = null;
        _holdRemaining = Duration.zero;
        _conflictSeatNo = seatNo;
        _conflictExpired = true;
      });
      _loadSeatMap();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _holding = false);
    }
  }

  Future<void> _releaseActiveHold() async {
    final hold = _activeHold;
    if (hold == null || _holding) return;

    final service = widget.reservationService;
    setState(() => _holding = true);
    try {
      await service?.releaseHold(hold.reservationId);
    } on GoneException {
      // Already expired — clear locally.
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      setState(() => _holding = false);
      return;
    }

    if (!mounted) return;
    setState(() {
      _activeHold = null;
      _holdRemaining = Duration.zero;
      _holding = false;
    });
    _loadSeatMap();
  }

  void _continueToPay() {
    final hold = _activeHold;
    if (hold == null) return;

    final proceed = widget.onProceedToCheckout;
    if (proceed != null) {
      proceed(hold);
      return;
    }

    widget.onConfirm?.call(hold.seatNo);
    Navigator.of(context).pop();
  }

  int? _findSuggestedSeat(int takenSeatNo) {
    for (final s in _seats) {
      if (s.status == SeatAvailability.available && s.seatNo != takenSeatNo) {
        return s.seatNo;
      }
    }
    return null;
  }

  String _formatDuration(Duration d) {
    final clamped = d.inSeconds.clamp(0, 99 * 60 + 59);
    final m = (clamped ~/ 60).toString().padLeft(2, '0');
    final s = (clamped % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatLockUntil(DateTime? until) {
    if (until == null) return '';
    final diff = until.difference(DateTime.now());
    if (diff.isNegative) return '00:00';
    return _formatDuration(diff);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _localeCtrl,
      builder: (context, _) {
        final s = _localeCtrl.strings;
        final locale = _localeCtrl.locale;
        final hold = _activeHold;
        final title = '${widget.trip.destination} · ${widget.trip.displayDepartureClock}';

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: SafarTopBar(
            showBack: true,
            title: title,
            activeLocale: locale,
            onLocaleChanged: _localeCtrl.setLocale,
          ),
          body: _conflictSeatNo != null
              ? SeatConflictView(
                  takenSeatNo: _conflictSeatNo!,
                  suggestedSeatNo: _findSuggestedSeat(_conflictSeatNo!),
                  refreshedSeats: _seats,
                  isHoldExpired: _conflictExpired,
                  strings: s,
                  formatLockTimer: _formatLockUntil,
                  onPickSeat: _selectSeat,
                )
              : Column(
                  children: [
                    // Legend row
                    Container(
                      color: AppTheme.surface,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _LegendItem(
                            icon: Icons.circle_outlined,
                            color: AppTheme.borderStrong,
                            label: s.seatLegendFree,
                          ),
                          _LegendItem(
                            icon: Icons.lock_outline_rounded,
                            color: AppTheme.accentAmber,
                            label: s.seatLegendLocked,
                          ),
                          _LegendItem(
                            icon: Icons.cancel_outlined,
                            color: AppTheme.inkMuted,
                            label: s.seatLegendTaken,
                          ),
                          _LegendItem(
                            icon: Icons.check_circle_rounded,
                            color: AppTheme.primaryTeal,
                            label: s.seatLegendSelected,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _loadingSeats
                          ? LoadingIndicator(message: s.loading)
                          : _loadError != null
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _loadError!,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: AppTheme.dangerInk,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        PrimaryButton(
                                          label: s.retry,
                                          variant: SafarButtonVariant.outlined,
                                          expand: false,
                                          onPressed: _loadSeatMap,
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : RefreshIndicator(
                                  color: AppTheme.primaryTeal,
                                  onRefresh: _loadSeatMap,
                                  child: SingleChildScrollView(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.all(16),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: AppTheme.surface,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: AppTheme.borderSlate),
                                      ),
                                      child: Column(
                                        children: [
                                          // Bus front header: Driver | AISLE | Door
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.canvasBg,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: AppTheme.borderSlate,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceBetween,
                                              children: [
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.donut_large_outlined,
                                                      size: 16,
                                                      color: AppTheme.inkSecondary,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      s.driverLabel,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w700,
                                                        color: AppTheme.inkSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                Text(
                                                  s.aisleLabel,
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 1.0,
                                                    color: AppTheme.inkMuted,
                                                  ),
                                                ),
                                                const Icon(
                                                  Icons.sensor_door_outlined,
                                                  size: 18,
                                                  color: AppTheme.inkSecondary,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          ..._buildRows(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                    ),
                    // Sticky bottom summary & checkout bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      decoration: const BoxDecoration(
                        color: AppTheme.surface,
                        border: Border(top: BorderSide(color: AppTheme.borderSlate)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hold != null) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 10,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          'Seat S${hold.seatNo}',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.inkPrimary,
                                          ),
                                        ),
                                        Text(
                                          s.fareText(widget.trip.fareEtb),
                                          style: AppTheme.tabular(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.primaryTeal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.amberSoft,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: AppTheme.amberBorder,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: const BoxDecoration(
                                            color: AppTheme.accentAmber,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _formatDuration(_holdRemaining),
                                          style: AppTheme.tabular(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.amberInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                            ],
                            PrimaryButton(
                              label: hold == null
                                  ? s.selectSeatCta
                                  : s.continueToPay(widget.trip.fareEtb),
                              variant: hold == null
                                  ? SafarButtonVariant.disabled
                                  : SafarButtonVariant.amberCta,
                              isLoading: _holding,
                              onPressed: hold == null ? null : _continueToPay,
                            ),
                            if (hold != null && widget.reservationService != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: TextButton(
                                  onPressed: _holding ? null : _releaseActiveHold,
                                  child: Text(
                                    s.releaseSeat,
                                    style: const TextStyle(
                                      color: AppTheme.inkSecondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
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

  List<Widget> _buildRows() {
    final rowCount = (_seats.length / 4).ceil();
    return List.generate(rowCount, (rowIdx) {
      final start = rowIdx * 4;
      final rowSeats = _seats.skip(start).take(4).toList();
      return Padding(
        padding: EdgeInsets.only(bottom: rowIdx < rowCount - 1 ? 10 : 0),
        child: Row(
          children: [
            Expanded(child: _buildSeatAt(rowSeats, 0)),
            const SizedBox(width: 8),
            Expanded(child: _buildSeatAt(rowSeats, 1)),
            const SizedBox(width: 24),
            Expanded(child: _buildSeatAt(rowSeats, 2)),
            const SizedBox(width: 8),
            Expanded(child: _buildSeatAt(rowSeats, 3)),
          ],
        ),
      );
    });
  }

  Widget _buildSeatAt(List<SeatModel> rowSeats, int idx) {
    if (idx >= rowSeats.length) return const SizedBox(height: 54);
    final seat = rowSeats[idx];
    final isHeldByMe = _activeHold?.seatNo == seat.seatNo;

    final SeatTileState tileState;
    if (isHeldByMe || (seat.isMine && seat.status == SeatAvailability.locked)) {
      tileState = SeatTileState.selected;
    } else {
      tileState = switch (seat.status) {
        SeatAvailability.booked => SeatTileState.occupied,
        SeatAvailability.locked => SeatTileState.locked,
        SeatAvailability.available => SeatTileState.free,
      };
    }

    return SeatTile(
      seatNo: seat.seatNo,
      state: tileState,
      lockTimerText: tileState == SeatTileState.locked
          ? _formatLockUntil(seat.lockedUntil)
          : null,
      onTap: () => _selectSeat(seat.seatNo),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _LegendItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondary,
          ),
        ),
      ],
    );
  }
}
