import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import 'safar_top_bar.dart';

/// Wavy `#0F5C53` hero header used on `01 Login` and `02 Register`.
class WavyHeroHeader extends StatelessWidget {
  final String headline;
  final AppLocale activeLocale;
  final ValueChanged<AppLocale> onLocaleChanged;

  const WavyHeroHeader({
    super.key,
    required this.headline,
    required this.activeLocale,
    required this.onLocaleChanged,
  });

  @override
  Widget build(BuildContext context) {
    final brand = AppStrings(activeLocale).brandName;

    return Stack(
      children: [
        Container(
          width: double.infinity,
          color: AppTheme.primaryTeal,
          padding: const EdgeInsets.only(bottom: 52),
          child: SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: AppTheme.heightTopBar,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.directions_bus_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            brand,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        LanguagePillSwitcher(
                          activeLocale: activeLocale,
                          onChanged: onLocaleChanged,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 360),
                    switchInCurve: Curves.easeInOutCubic,
                    switchOutCurve: Curves.easeInOutCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.25),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: Text(
                      headline,
                      key: ValueKey(headline),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -1,
          height: 40,
          child: CustomPaint(
            painter: _ThreeDipWavePainter(color: AppTheme.surface),
          ),
        ),
      ],
    );
  }
}

class _ThreeDipWavePainter extends CustomPainter {
  final Color color;

  const _ThreeDipWavePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, 8)
      ..cubicTo(w * 0.08, 8, w * 0.12, h * 0.85, w * 0.21, h * 0.82)
      ..cubicTo(w * 0.30, h * 0.78, w * 0.33, 6, w * 0.43, 8)
      ..cubicTo(w * 0.51, 10, w * 0.53, h * 0.92, w * 0.62, h * 0.90)
      ..cubicTo(w * 0.71, h * 0.88, w * 0.75, 10, w * 0.83, 12)
      ..cubicTo(w * 0.90, 14, w * 0.94, h * 0.76, w, h * 0.42)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ThreeDipWavePainter oldDelegate) =>
      oldDelegate.color != color;
}
