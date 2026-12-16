import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

enum SafarBadgeKind {
  paid,
  boarding,
  boardingLowSeat,
  locked,
  cancelled,
  departed,
  offlinePass,
}

/// Pill status badge matching Component Library v2 (`Badge/Status`).
class StatusBadge extends StatelessWidget {
  final String label;
  final SafarBadgeKind kind;
  final bool showDot;
  final bool onDarkSurface;

  const StatusBadge({
    super.key,
    required this.label,
    required this.kind,
    this.showDot = false,
    this.onDarkSurface = false,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    Color? borderColor;

    switch (kind) {
      case SafarBadgeKind.paid:
        bg = onDarkSurface ? AppTheme.surface : AppTheme.successBg;
        fg = AppTheme.successInk;
        break;
      case SafarBadgeKind.boarding:
        bg = AppTheme.infoBg;
        fg = AppTheme.infoInk;
        break;
      case SafarBadgeKind.boardingLowSeat:
        bg = AppTheme.amberSoft;
        fg = AppTheme.amberInk;
        borderColor = AppTheme.amberBorder;
        break;
      case SafarBadgeKind.locked:
        bg = AppTheme.amberSoft;
        fg = AppTheme.amberInk;
        borderColor = AppTheme.amberBorder;
        break;
      case SafarBadgeKind.cancelled:
        bg = AppTheme.dangerBg;
        fg = AppTheme.dangerInk;
        break;
      case SafarBadgeKind.departed:
        bg = AppTheme.surfaceMuted;
        fg = AppTheme.inkSecondary;
        break;
      case SafarBadgeKind.offlinePass:
        bg = AppTheme.surface;
        fg = AppTheme.primaryTeal;
        borderColor = AppTheme.borderSlate;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: fg,
              letterSpacing: 0.2,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
