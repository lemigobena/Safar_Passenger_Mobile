import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

enum UssdBannerVariant {
  /// Outlined compact row (`Offline? Dial *842# ›`) on `03 Search Trips`.
  compact,

  /// Offline cached indicator (`Offline · Synced 09:12` | `Cached`) on `08`.
  amberSync,

  /// Soft amber hint banner (`12 Amharic (AM)`).
  softAmber,
}

/// USSD / offline banner matching Component Library v2 (`Banner/USSD_Offline`).
class UssdOfflineBanner extends StatelessWidget {
  final String text;
  final String? trailingText;
  final UssdBannerVariant variant;
  final VoidCallback? onTap;

  const UssdOfflineBanner({
    super.key,
    required this.text,
    this.trailingText,
    this.variant = UssdBannerVariant.compact,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (variant == UssdBannerVariant.amberSync) {
      return Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              border: Border.all(color: AppTheme.borderSlate),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl - 1),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4, color: AppTheme.accentAmber),
                    const SizedBox(width: 10),
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 18,
                      color: AppTheme.accentAmber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          text,
                          style: const TextStyle(
                            color: AppTheme.inkPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ),
                    ),
                    if (trailingText != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Center(
                          child: Text(
                            trailingText!,
                            style: const TextStyle(
                              color: AppTheme.inkSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (variant == UssdBannerVariant.softAmber) {
      return Material(
        color: AppTheme.amberSoft,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              border: Border.all(color: AppTheme.amberBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: AppTheme.amberInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailingText != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    trailingText!,
                    style: const TextStyle(
                      color: AppTheme.amberInk,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            border: Border.all(color: AppTheme.primaryTeal),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.call_outlined,
                size: 18,
                color: AppTheme.primaryTeal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    color: AppTheme.primaryTeal,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onTap != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppTheme.primaryTeal,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
