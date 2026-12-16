import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';

/// 3-tab bottom navigation bar matching Component Library v2 (`Nav/BottomBar`):
/// Top `#0F5C53` indicator bar on the active tab (`Search`, `Tickets`, `Profile`).
class SafarBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final AppStrings strings;

  const SafarBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (icon: Icons.search_rounded, activeIcon: Icons.search_rounded, label: strings.navSearch),
      (
        icon: Icons.confirmation_number_outlined,
        activeIcon: Icons.confirmation_number_rounded,
        label: strings.navTickets,
      ),
      (
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: strings.navProfile,
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.borderSlate)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: AppTheme.heightBottomNav,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final selected = index == currentIndex;
              final color = selected ? AppTheme.primaryTeal : AppTheme.inkSecondary;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: item.label,
                  child: InkWell(
                    onTap: () => onTap(index),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          height: 2.5,
                          color: selected ? AppTheme.primaryTeal : Colors.transparent,
                        ),
                        Icon(
                          selected ? item.activeIcon : item.icon,
                          color: color,
                          size: 22,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
