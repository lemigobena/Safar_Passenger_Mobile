import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

enum SafarButtonVariant {
  tealPrimary,
  amberCta,
  outlined,
  dangerOutlined,
  disabled,
}

/// 52px-tall Safar v2 button matching Component Library (`Button/Safar`).
///
/// Uses dark ink (`#0F172A`) on [SafarButtonVariant.amberCta] (`#D97706`)
/// for accessible contrast matching screens `04` and `05`.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final SafarButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final double? height;
  final bool expand;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = SafarButtonVariant.tealPrimary,
    this.isLoading = false,
    this.icon,
    this.height = AppTheme.heightButton,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveEnabled =
        onPressed != null && !isLoading && variant != SafarButtonVariant.disabled;

    Color background;
    Color foreground;
    BorderSide? side;

    if (!effectiveEnabled) {
      background = AppTheme.surfaceMuted;
      foreground = AppTheme.inkMuted;
      side = const BorderSide(color: AppTheme.borderSlate);
    } else {
      switch (variant) {
        case SafarButtonVariant.tealPrimary:
          background = AppTheme.primaryTeal;
          foreground = Colors.white;
          break;
        case SafarButtonVariant.amberCta:
          background = AppTheme.accentAmber;
          foreground = AppTheme.inkPrimary;
          break;
        case SafarButtonVariant.outlined:
          background = AppTheme.surface;
          foreground = AppTheme.primaryTeal;
          side = const BorderSide(color: AppTheme.primaryTeal, width: 1.5);
          break;
        case SafarButtonVariant.dangerOutlined:
          background = AppTheme.surface;
          foreground = AppTheme.dangerInk;
          side = const BorderSide(color: AppTheme.dangerBg, width: 1.5);
          break;
        case SafarButtonVariant.disabled:
          background = AppTheme.surfaceMuted;
          foreground = AppTheme.inkMuted;
          side = const BorderSide(color: AppTheme.borderSlate);
          break;
      }
    }

    final child = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(foreground),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: foreground),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ),
            ],
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: height,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          side: side ?? BorderSide.none,
        ),
        child: InkWell(
          onTap: effectiveEnabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
