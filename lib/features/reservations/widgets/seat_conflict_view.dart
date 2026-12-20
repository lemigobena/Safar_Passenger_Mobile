import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../models/reservation_model.dart';
import 'seat_tile.dart';

/// `Passenger / 09 Seat Conflict & Retry` recovery view for `409 Conflict`
/// and `410 Gone` (10-minute hold expired).
class SeatConflictView extends StatelessWidget {
  final int takenSeatNo;
  final int? suggestedSeatNo;
  final List<SeatModel> refreshedSeats;
  final bool isHoldExpired;
  final AppStrings strings;
  final ValueChanged<int> onPickSeat;
  final String Function(DateTime? lockedUntil) formatLockTimer;

  const SeatConflictView({
    super.key,
    required this.takenSeatNo,
    this.suggestedSeatNo,
    required this.refreshedSeats,
    this.isHoldExpired = false,
    required this.strings,
    required this.onPickSeat,
    required this.formatLockTimer,
  });

  @override
  Widget build(BuildContext context) {
    final previewSeats = refreshedSeats.take(8).toList();
    final rows = (previewSeats.length / 4).ceil();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              border: Border.all(color: AppTheme.dangerInk, width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.dangerInk,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.seatJustTaken(takenSeatNo),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.dangerInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        strings.selectAnotherFreeSeat,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (previewSeats.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                border: Border.all(color: AppTheme.borderSlate),
              ),
              child: Column(
                children: List.generate(rows, (rowIdx) {
                  final start = rowIdx * 4;
                  final rowSeats = previewSeats.skip(start).take(4).toList();
                  return Padding(
                    padding: EdgeInsets.only(bottom: rowIdx < rows - 1 ? 10 : 0),
                    child: Row(
                      children: [
                        Expanded(child: _buildPreviewTile(rowSeats, 0)),
                        const SizedBox(width: 8),
                        Expanded(child: _buildPreviewTile(rowSeats, 1)),
                        const SizedBox(width: 24),
                        Expanded(child: _buildPreviewTile(rowSeats, 2)),
                        const SizedBox(width: 8),
                        Expanded(child: _buildPreviewTile(rowSeats, 3)),
                      ],
                    ),
                  );
                }),
              ),
            ),
          if (isHoldExpired) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.amberSoft,
                borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                border: Border.all(color: AppTheme.amberBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.holdExpiredTitle,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.amberInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.holdExpiredBody,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.amberInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (suggestedSeatNo != null)
            PrimaryButton(
              label: strings.pickSuggestedSeat(suggestedSeatNo!),
              onPressed: () => onPickSeat(suggestedSeatNo!),
            ),
        ],
      ),
    );
  }

  Widget _buildPreviewTile(List<SeatModel> rowSeats, int idx) {
    if (idx >= rowSeats.length) return const SizedBox(height: 54);
    final seat = rowSeats[idx];
    final state = switch (seat.status) {
      SeatAvailability.booked => SeatTileState.occupied,
      SeatAvailability.locked => SeatTileState.locked,
      SeatAvailability.available =>
        seat.seatNo == suggestedSeatNo ? SeatTileState.suggested : SeatTileState.free,
    };
    return SeatTile(
      seatNo: seat.seatNo,
      state: state,
      lockTimerText: seat.status == SeatAvailability.locked
          ? formatLockTimer(seat.lockedUntil)
          : null,
      onTap: seat.status == SeatAvailability.available
          ? () => onPickSeat(seat.seatNo)
          : null,
    );
  }
}
