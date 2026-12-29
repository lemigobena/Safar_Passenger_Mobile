import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/safar_top_bar.dart';
import '../../auth/services/auth_service.dart';
import '../../reservations/models/reservation_model.dart';
import '../../trips/models/trip_model.dart';
import '../services/payment_service.dart';
import '../widgets/wallet_option_card.dart';

/// `Passenger / 05 Mobile Money Checkout` screen.
///
/// Only `Telebirr` and `CBE Birr` are enabled (`M-Pesa` removed per spec;
/// Pay-at-Station explicitly disabled).
class PaymentScreen extends StatefulWidget {
  final TripModel trip;
  final HoldResult hold;
  final LocaleController localeController;
  final PaymentService? paymentService;
  final String? defaultPhone;
  final ValueChanged<ReservationModel> onPaid;
  final VoidCallback? onHoldExpired;

  const PaymentScreen({
    super.key,
    required this.trip,
    required this.hold,
    required this.localeController,
    required this.onPaid,
    this.paymentService,
    this.defaultPhone,
    this.onHoldExpired,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  MobileMoneyProvider _provider = MobileMoneyProvider.telebirr;
  late final TextEditingController _phoneCtrl;
  Timer? _countdownTimer;
  Timer? _pollTimer;
  late Duration _remaining;
  bool _submitting = false;
  bool _polling = false;
  String? _pendingTxRef;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(
      text: widget.defaultPhone != null && widget.defaultPhone!.isNotEmpty
          ? widget.defaultPhone!
          : '+251 911 234 567',
    );
    _syncRemaining();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _syncRemaining();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pollTimer?.cancel();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _syncRemaining() {
    final diff = widget.hold.lockedUntil.difference(DateTime.now());
    if (diff.isNegative || diff == Duration.zero) {
      _countdownTimer?.cancel();
      _pollTimer?.cancel();
      setState(() => _remaining = Duration.zero);
      widget.onHoldExpired?.call();
      return;
    }
    setState(() => _remaining = diff);
  }

  String _formatDuration(Duration d) {
    final clamped = d.inSeconds.clamp(0, 99 * 60 + 59);
    final m = (clamped ~/ 60).toString().padLeft(2, '0');
    final s = (clamped % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _pay() async {
    final s = widget.localeController.strings;
    final phone = _phoneCtrl.text.trim();
    if (!AuthService.isValidEthiopianPhone(phone)) {
      setState(() => _error = s.invalidPhoneError);
      return;
    }

    final service = widget.paymentService;
    if (service == null || service.apiClient == null) {
      widget.onPaid(
        ReservationModel(
          id: widget.hold.reservationId,
          tripId: widget.trip.id,
          bookingCode: widget.hold.bookingCode,
          route: '${widget.trip.origin} → ${widget.trip.destination}',
          origin: widget.trip.origin,
          destination: widget.trip.destination,
          departureTime: widget.trip.displayDepartureClock,
          plateNo: widget.trip.plateNo,
          seatNo: widget.hold.seatNo,
          amountEtb: widget.trip.fareEtb,
          status: 'Confirmed',
          paymentStatus: 'Paid',
        ),
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final init = await service.initiatePayment(
        reservationId: widget.hold.reservationId,
        provider: _provider,
        payerPhone: phone,
        fallbackFare: widget.trip.fareEtb,
      );
      if (!mounted) return;
      setState(() {
        _pendingTxRef = init.txRef;
        _submitting = false;
        _polling = true;
      });
      _startPolling(init.txRef);
      await _showSimulatedUssdPrompt(init.txRef);
    } on GoneException {
      if (!mounted) return;
      setState(() => _submitting = false);
      widget.onHoldExpired?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  Future<bool> _checkStatusOnce(String txRef) async {
    final st = await widget.paymentService!.fetchPaymentStatus(txRef);
    if (!mounted) return true;
    if (st.isPaid) {
      _pollTimer?.cancel();
      setState(() => _polling = false);
      widget.onPaid(
        ReservationModel(
          id: widget.hold.reservationId,
          tripId: widget.trip.id,
          bookingCode: st.bookingCode.isNotEmpty
              ? st.bookingCode
              : widget.hold.bookingCode,
          route: '${widget.trip.origin} → ${widget.trip.destination}',
          origin: widget.trip.origin,
          destination: widget.trip.destination,
          departureTime: widget.trip.displayDepartureClock,
          plateNo: widget.trip.plateNo,
          seatNo: widget.hold.seatNo,
          amountEtb: widget.trip.fareEtb,
          status: 'Confirmed',
          paymentStatus: 'Paid',
        ),
      );
      return true;
    }
    if (st.isRefundPending || st.status == 'Failed') {
      _pollTimer?.cancel();
      setState(() {
        _polling = false;
        _error = st.isRefundPending
            ? 'Hold expired during payment — refund is pending.'
            : 'Payment failed. Please retry.';
      });
      return true;
    }
    return false;
  }

  Future<void> _recheckPendingPayment() async {
    final txRef = _pendingTxRef;
    if (txRef == null || widget.paymentService == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final done = await _checkStatusOnce(txRef);
      if (!done && mounted) {
        _startPolling(txRef);
        setState(() => _polling = true);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _startPolling(String txRef) {
    _pollTimer?.cancel();
    var attempts = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      attempts += 1;
      if (attempts > 20 || !mounted) {
        _pollTimer?.cancel();
        if (mounted) setState(() => _polling = false);
        return;
      }

      try {
        await _checkStatusOnce(txRef);
      } catch (_) {
        // Keep polling gracefully on transient hiccups.
      }
    });
  }

  Future<void> _showSimulatedUssdPrompt(String txRef) async {
    final service = widget.paymentService;
    if (service == null || service.apiClient == null || !mounted) return;

    final pinCtrl = TextEditingController();
    String? dialogError;
    bool busy = false;
    final providerLabel = _provider.displayName;

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> submitDecision(String decision) async {
              final pin = pinCtrl.text.trim();
              if (decision == 'APPROVE' &&
                  !RegExp(r'^\d{4,6}$').hasMatch(pin)) {
                setDialogState(() {
                  dialogError = 'Enter a 4–6 digit simulated PIN.';
                });
                return;
              }

              setDialogState(() {
                busy = true;
                dialogError = null;
              });

              try {
                await service.simulateUssdConfirm(
                  txRef: txRef,
                  provider: _provider,
                  decision: decision,
                  pin: decision == 'APPROVE' ? pin : null,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  await _checkStatusOnce(txRef);
                }
              } on ApiException catch (e) {
                if (ctx.mounted) {
                  setDialogState(() {
                    busy = false;
                    dialogError = e.message;
                  });
                }
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.amberSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'SIMULATED USSD PUSH',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: AppTheme.amberInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$providerLabel Payment Request',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pay ${widget.trip.fareEtb} ETB to SAFAR Intercity for seat S${widget.hold.seatNo}?',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ref: $txRef',
                    style: AppTheme.tabular(
                      fontSize: 12,
                      color: AppTheme.inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    maxLength: 6,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Enter simulated PIN (4–6 digits)',
                      hintText: '1234',
                      counterText: '',
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        color: AppTheme.dangerInk,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => submitDecision('DECLINE'),
                  child: const Text(
                    'Decline',
                    style: TextStyle(
                      color: AppTheme.dangerInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: busy ? null : () => submitDecision('APPROVE'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primaryTeal,
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Confirm & Pay',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      pinCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final s = widget.localeController.strings;
        final locale = widget.localeController.locale;
        final providerLabel = _provider == MobileMoneyProvider.telebirr
            ? s.telebirr
            : s.cbeBirr;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: SafarTopBar(
            showBack: true,
            title: s.checkoutTitle,
            activeLocale: locale,
            onLocaleChanged: widget.localeController.setLocale,
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Hold countdown banner
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              color: AppTheme.accentAmber,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.seatHeld(widget.hold.seatNo),
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkPrimary,
                                ),
                              ),
                            ),
                            Text(
                              _formatDuration(_remaining),
                              style: AppTheme.tabular(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.amberInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Trip summary card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${widget.trip.originSubtitle} → ${widget.trip.destination}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.inkPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  s.fareText(widget.trip.fareEtb),
                                  style: AppTheme.tabular(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryTeal,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _SummaryChip('Today ${widget.trip.displayDepartureClock}'),
                                _SummaryChip('Seat S${widget.hold.seatNo}'),
                                if (widget.trip.plateNo.isNotEmpty)
                                  _SummaryChip(widget.trip.plateNo),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      s.payWith,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    WalletOptionCard(
                      title: s.telebirr,
                      icon: Icons.account_balance_wallet_outlined,
                      selected: _provider == MobileMoneyProvider.telebirr,
                      onTap: () => setState(
                        () => _provider = MobileMoneyProvider.telebirr,
                      ),
                    ),
                    const SizedBox(height: 10),
                    WalletOptionCard(
                      title: s.cbeBirr,
                      icon: Icons.account_balance_outlined,
                      selected: _provider == MobileMoneyProvider.cbeBirr,
                      onTap: () => setState(
                        () => _provider = MobileMoneyProvider.cbeBirr,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          style: AppTheme.tabular(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkPrimary,
                          ),
                          decoration: InputDecoration(
                            labelText: s.walletPhoneLabel,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 4),
                          ),
                        ),
                      ),
                    ),
                    if (_polling) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.tealSoft,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusControl),
                          border: Border.all(color: AppTheme.primaryTeal),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppTheme.primaryTeal,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '${s.awaitingPayment}${_pendingTxRef != null ? '\nRef: $_pendingTxRef' : ''}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryTeal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_pendingTxRef != null) ...[
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _showSimulatedUssdPrompt(_pendingTxRef!),
                                  icon: const Icon(Icons.phonelink_ring_rounded,
                                      size: 16),
                                  label: const Text(
                                    'Open USSD Prompt',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.primaryTeal,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.dangerBg,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusControl),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppTheme.dangerInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                decoration: const BoxDecoration(
                  color: AppTheme.surface,
                  border: Border(top: BorderSide(color: AppTheme.borderSlate)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 14,
                            color: AppTheme.inkSecondary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              s.mobileMoneyOnly,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      PrimaryButton(
                        label: _polling
                            ? s.awaitingPayment
                            : (_pendingTxRef != null
                                ? 'Check Payment Status'
                                : s.payViaProvider(
                                    widget.trip.fareEtb,
                                    providerLabel,
                                  )),
                        variant: _polling
                            ? SafarButtonVariant.disabled
                            : (_pendingTxRef != null
                                ? SafarButtonVariant.outlined
                                : SafarButtonVariant.amberCta),
                        isLoading: _submitting,
                        onPressed: _remaining == Duration.zero || _polling
                            ? null
                            : (_pendingTxRef != null
                                ? _recheckPendingPayment
                                : _pay),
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
}

class _SummaryChip extends StatelessWidget {
  final String text;

  const _SummaryChip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.canvasBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      child: Text(
        text,
        style: AppTheme.tabular(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.inkPrimary,
        ),
      ),
    );
  }
}
