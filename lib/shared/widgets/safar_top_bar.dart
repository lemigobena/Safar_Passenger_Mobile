import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';

/// Pill-shaped `EN | AM | AO` switcher matching Component Library v2 (`TopBar/SafarPassenger`).
class LanguagePillSwitcher extends StatelessWidget {
  final AppLocale activeLocale;
  final ValueChanged<AppLocale> onChanged;

  const LanguagePillSwitcher({
    super.key,
    required this.activeLocale,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Language switcher',
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppTheme.tealHighlight,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: AppLocale.values.map((locale) {
            final isActive = locale == activeLocale;
            return Semantics(
              button: true,
              selected: isActive,
              label: locale.englishName,
              child: InkWell(
                onTap: () => onChanged(locale),
                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isActive ? AppTheme.tealSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  ),
                  child: Text(
                    locale.code,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isActive ? AppTheme.primaryTeal : Colors.white,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Top app bar matching Component Library v2 (`Mode=Brand`, `Mode=Back`).
class SafarTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final bool showBack;
  final VoidCallback? onBack;
  final AppLocale activeLocale;
  final ValueChanged<AppLocale> onLocaleChanged;
  final List<Widget>? trailingActions;

  const SafarTopBar({
    super.key,
    this.title,
    this.showBack = false,
    this.onBack,
    required this.activeLocale,
    required this.onLocaleChanged,
    this.trailingActions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(AppTheme.heightTopBar);

  @override
  Widget build(BuildContext context) {
    final displayTitle = title ?? AppStrings(activeLocale).brandPassenger;

    return Material(
      color: AppTheme.primaryTeal,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppTheme.heightTopBar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                if (showBack)
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    tooltip: AppStrings(activeLocale).back,
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(left: 4, right: 8),
                    child: Icon(
                      Icons.directions_bus_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                Expanded(
                  child: Text(
                    displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ...?trailingActions,
                LanguagePillSwitcher(
                  activeLocale: activeLocale,
                  onChanged: onLocaleChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
