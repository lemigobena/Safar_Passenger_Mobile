import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/safar_top_bar.dart';

/// `Passenger / 10 Login Lockout` screen/state (`403 ACCOUNT_LOCKED`).
///
/// Anchors the countdown to [lockedUntil] using [DateTime.now] so the timer
/// stays accurate across rebuilds and app background/resume.
class LoginLockoutView extends StatefulWidget {
  final DateTime lockedUntil;
  final int failedAttempts;
  final AppLocale activeLocale;
  final ValueChanged<AppLocale> onLocaleChanged;
  final VoidCallback onLockoutExpired;
  final VoidCallback onRecoverOtp;

  const LoginLockoutView({
    super.key,
    required this.lockedUntil,
    this.failedAttempts = AppConfig.maxLoginAttempts,
    required this.activeLocale,
    required this.onLocaleChanged,
    required this.onLockoutExpired,
    required this.onRecoverOtp,
  });

  @override
  State<LoginLockoutView> createState() => _LoginLockoutViewState();
}

class _LoginLockoutViewState extends State<LoginLockoutView> {
  Timer? _timer;
  late Duration _remaining;
  bool _notifiedExpired = false;

  @override
  void initState() {
    super.initState();
    _syncRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(_syncRemaining);
    });
  }

  @override
  void didUpdateWidget(covariant LoginLockoutView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lockedUntil != widget.lockedUntil) {
      _notifiedExpired = false;
      _syncRemaining();
    }
  }

  void _syncRemaining() {
    final diff = widget.lockedUntil.difference(DateTime.now());
    if (diff.isNegative || diff == Duration.zero) {
      _remaining = Duration.zero;
      _timer?.cancel();
      if (!_notifiedExpired) {
        _notifiedExpired = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onLockoutExpired();
        });
      }
    } else {
      _remaining = diff;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 99 * 60 + 59);
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.activeLocale);
    final timerText = _formatDuration(_remaining);

    return Scaffold(
      backgroundColor: AppTheme.canvasBg,
      appBar: SafarTopBar(
        activeLocale: widget.activeLocale,
        onLocaleChanged: widget.onLocaleChanged,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  border: Border.all(color: AppTheme.dangerInk, width: 1.5),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppTheme.dangerInk,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.security_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      s.lockedFor(timerText),
                      textAlign: TextAlign.center,
                      style: AppTheme.tabular(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.dangerInk,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.failedAttempts(widget.failedAttempts),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: s.signInLocked(timerText),
                variant: SafarButtonVariant.disabled,
                onPressed: null,
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                label: s.recoverViaSmsOtp,
                variant: SafarButtonVariant.outlined,
                onPressed: widget.onRecoverOtp,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
