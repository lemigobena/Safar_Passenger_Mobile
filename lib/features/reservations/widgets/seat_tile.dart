import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

enum SeatTileState {
  free,
  locked,
  occupied,
  selected,
  suggested,
}

/// Interactive seat tile matching Component Library v2 (`Seat/Tile`) and
/// Figma screens `04 Interactive Seat Map` and `09 Seat Conflict & Retry`.
class SeatTile extends StatelessWidget {
  final int seatNo;
  final SeatTileState state;
  final String? lockTimerText;
  final VoidCallback? onTap;

  const SeatTile({
    super.key,
    required this.seatNo,
    required this.state,
    this.lockTimerText,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = 'S$seatNo';
    Color bg;
    Color fg;
    Color borderColor;
    double borderWidth = 1;
    Widget content;
    String semanticState;

    switch (state) {
      case SeatTileState.free:
        bg = AppTheme.surface;
        fg = AppTheme.inkPrimary;
        borderColor = AppTheme.borderSlate;
        semanticState = 'Available';
        content = Text(
          label,
          style: AppTheme.tabular(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        );
        break;
      case SeatTileState.locked:
        bg = AppTheme.amberSoft;
        fg = AppTheme.amberInk;
        borderColor = AppTheme.amberBorder;
        semanticState = 'Locked ${lockTimerText ?? ''}';
        content = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline_rounded, size: 14, color: fg),
            if (lockTimerText != null && lockTimerText!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                lockTimerText!,
                style: AppTheme.tabular(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ],
        );
        break;
      case SeatTileState.occupied:
        bg = AppTheme.surfaceMuted;
        fg = AppTheme.inkMuted;
        borderColor = AppTheme.borderSlate;
        semanticState = 'Taken';
        content = Icon(Icons.close_rounded, size: 18, color: fg);
        break;
      case SeatTileState.selected:
        bg = AppTheme.primaryTeal;
        fg = Colors.white;
        borderColor = AppTheme.primaryTeal;
        semanticState = 'Selected';
        content = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTheme.tabular(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            const SizedBox(height: 2),
            Icon(Icons.check_circle_outline_rounded, size: 14, color: fg),
          ],
        );
        break;
      case SeatTileState.suggested:
        bg = AppTheme.tealSoft;
        fg = AppTheme.primaryTeal;
        borderColor = AppTheme.primaryTeal;
        borderWidth = 1.6;
        semanticState = 'Suggested available seat';
        content = Text(
          label,
          style: AppTheme.tabular(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        );
        break;
    }

    final interactive = state == SeatTileState.free ||
        state == SeatTileState.selected ||
        state == SeatTileState.suggested;

    return Semantics(
      button: interactive,
      selected: state == SeatTileState.selected,
      enabled: interactive,
      label: 'Seat $label, $semanticState',
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSeat),
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
        child: InkWell(
          onTap: interactive ? onTap : null,
          borderRadius: BorderRadius.circular(AppTheme.radiusSeat),
          child: SizedBox(
            height: 54,
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}
