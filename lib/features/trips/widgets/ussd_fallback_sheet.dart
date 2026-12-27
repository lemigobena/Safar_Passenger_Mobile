import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/services/auth_service.dart';
import '../services/trip_service.dart';

/// Opens the in-app `*842#` USSD fallback sheet wired to
/// `POST /api/ussd/passenger/simulator` (authenticated passenger session).
Future<void> showUssdFallbackSheet({
  required BuildContext context,
  required AppStrings strings,
  TripService? tripService,
  String? defaultPhone,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _UssdFallbackSheetBody(
      strings: strings,
      tripService: tripService,
      defaultPhone: defaultPhone,
    ),
  );
}

class _UssdFallbackSheetBody extends StatefulWidget {
  final AppStrings strings;
  final TripService? tripService;
  final String? defaultPhone;

  const _UssdFallbackSheetBody({
    required this.strings,
    this.tripService,
    this.defaultPhone,
  });

  @override
  State<_UssdFallbackSheetBody> createState() => _UssdFallbackSheetBodyState();
}

class _UssdFallbackSheetBodyState extends State<_UssdFallbackSheetBody> {
  late final TextEditingController _phoneCtrl;
  final TextEditingController _replyCtrl = TextEditingController();
  late final String _sessionId;
  final List<String> _inputs = [];
  String? _menuText;
  String? _error;
  bool _ended = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _sessionId = 'APP-${DateTime.now().millisecondsSinceEpoch}';
    _phoneCtrl = TextEditingController(
      text: AuthService.toLocalDigits(widget.defaultPhone),
    );
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _send({String? nextReply}) async {
    final service = widget.tripService;
    if (service == null) {
      setState(() {
        _menuText = '1. English\n2. አማርኛ\n3. Afaan Oromoo\n\n(Dial ${AppConfig.ussdCode} on any GSM phone.)';
      });
      return;
    }

    final addedReply = nextReply != null && nextReply.trim().isNotEmpty;
    if (addedReply) {
      _inputs.add(nextReply.trim());
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await service.sendUssdInput(
        sessionId: _sessionId,
        text: _inputs.join('*'),
      );
      if (!mounted) return;
      setState(() {
        _menuText = res.message;
        _ended = res.isEnded;
        _replyCtrl.clear();
      });
    } on ApiException catch (e) {
      if (addedReply && _inputs.isNotEmpty) _inputs.removeLast();
      if (!mounted) return;
      setState(() {
        _error = e.statusCode == 401
            ? 'Sign in as a passenger to use the ${AppConfig.ussdCode} USSD simulator.'
            : e.message;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _resetSession() {
    setState(() {
      _inputs.clear();
      _menuText = null;
      _ended = false;
      _error = null;
      _replyCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTeal,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.call_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.bookViaUssdTitle,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.inkPrimary,
                        ),
                      ),
                      Text(
                        s.bookViaUssdSubtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_phoneCtrl.text.isNotEmpty) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _phoneCtrl,
                readOnly: true,
                decoration: InputDecoration(
                  labelText: s.phoneNumber,
                  prefixText: '+251 ',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppTheme.dangerInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_menuText != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.canvasBg,
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                  border: Border.all(color: AppTheme.borderSlate),
                ),
                child: Text(
                  _menuText!,
                  style: AppTheme.tabular(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkPrimary,
                  ),
                ),
              ),
              if (!_ended) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _replyCtrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (v) => _send(nextReply: v),
                  decoration: const InputDecoration(
                    hintText: 'Enter menu option (e.g. 1)',
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
            if (_menuText == null)
              PrimaryButton(
                label: s.dialUssdCta,
                icon: Icons.call_rounded,
                isLoading: _loading,
                onPressed: () => _send(),
              )
            else if (!_ended)
              PrimaryButton(
                label: 'Send',
                isLoading: _loading,
                onPressed: () => _send(nextReply: _replyCtrl.text),
              )
            else
              PrimaryButton(
                label: 'Start New *842# Session',
                variant: SafarButtonVariant.outlined,
                onPressed: _resetSession,
              ),
          ],
        ),
      ),
    );
  }
}
