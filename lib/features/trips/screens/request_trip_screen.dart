import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/safar_top_bar.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';

/// `Passenger / 07 Request a Trip` (Demand Signal) wired to
/// `POST /api/passengers/trip-requests`.
class RequestTripScreen extends StatefulWidget {
  final TripService? tripService;
  final LocaleController localeController;
  final List<RouteModel> routes;
  final String? initialOrigin;
  final String? initialDestination;
  final DateTime? initialDate;
  final String? timeLabel;

  const RequestTripScreen({
    super.key,
    required this.localeController,
    this.tripService,
    this.routes = const [],
    this.initialOrigin,
    this.initialDestination,
    this.initialDate,
    this.timeLabel,
  });

  @override
  State<RequestTripScreen> createState() => _RequestTripScreenState();
}

class _RequestTripScreenState extends State<RequestTripScreen> {
  late final TextEditingController _originCtrl;
  late final TextEditingController _destinationCtrl;
  late DateTime _selectedDate;
  int _seatsNeeded = 1;
  RouteModel? _selectedRoute;
  bool _isSubmitting = false;
  bool _submitted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _originCtrl = TextEditingController(
      text: widget.initialOrigin ?? 'Addis Ababa (Mercato)',
    );
    _destinationCtrl = TextEditingController(
      text: widget.initialDestination ?? 'Bahir Dar',
    );
    _selectedRoute = _matchRoute();
  }

  @override
  void dispose() {
    _originCtrl.dispose();
    _destinationCtrl.dispose();
    super.dispose();
  }

  RouteModel? _matchRoute() {
    if (widget.routes.isEmpty) return null;
    final o = _originCtrl.text.trim().toLowerCase();
    final d = _destinationCtrl.text.trim().toLowerCase();
    for (final r in widget.routes) {
      final originMatch = o.isEmpty ||
          o.contains(r.origin.toLowerCase()) ||
          r.origin.toLowerCase().contains(o);
      final destMatch = d.isEmpty ||
          d.contains(r.destination.toLowerCase()) ||
          r.destination.toLowerCase().contains(d);
      if (originMatch && destMatch) return r;
    }
    return widget.routes.first;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  String _formatWindow(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final window = widget.timeLabel ?? '18:00 - 20:00';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} · $window';
  }

  Future<void> _submit() async {
    final s = widget.localeController.strings;
    final route = _selectedRoute ?? _matchRoute();

    final service = widget.tripService;
    if (service == null || service.apiClient == null || route == null) {
      setState(() {
        _submitted = true;
        _error = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.tripRequestSubmitted)),
        );
      }
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await service.createTripRequest(
        routeId: route.id,
        requestedDate: _selectedDate,
        seatsRequested: _seatsNeeded,
      );
      if (!mounted) return;
      setState(() => _submitted = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.tripRequestSubmitted)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final locale = widget.localeController.locale;
        final s = widget.localeController.strings;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: SafarTopBar(
            showBack: true,
            title: AppStrings(locale).requestTripSubtitle,
            activeLocale: locale,
            onLocaleChanged: widget.localeController.setLocale,
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: AppTheme.surfaceMuted,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.bus_alert_outlined,
                        color: AppTheme.inkPrimary,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.timeLabel != null
                        ? s.noTripsAtTime(widget.timeLabel!)
                        : s.noTripsFound,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.requestTripSubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerBg,
                        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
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
                    const SizedBox(height: 12),
                  ],
                  if (_submitted) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.successBg,
                        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            color: AppTheme.successInk,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.tripRequestSubmitted,
                              style: const TextStyle(
                                color: AppTheme.successInk,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _FieldLabel(s.originStation),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _originCtrl,
                    onChanged: (_) => setState(() => _selectedRoute = _matchRoute()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.trip_origin_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(s.destination),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _destinationCtrl,
                    onChanged: (_) => setState(() => _selectedRoute = _matchRoute()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(s.preferredDateTimeWindow),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                        border: Border.all(color: AppTheme.borderSlate),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: AppTheme.inkSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _formatWindow(_selectedDate),
                              style: AppTheme.tabular(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.inkPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(s.seatsNeeded),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int>(
                    initialValue: _seatsNeeded,
                    items: List.generate(
                      10,
                      (i) => DropdownMenuItem(
                        value: i + 1,
                        child: Text(i == 0 ? '1 Seat' : '${i + 1} Seats'),
                      ),
                    ),
                    onChanged: (v) => setState(() => _seatsNeeded = v ?? 1),
                  ),
                  const SizedBox(height: 28),
                  PrimaryButton(
                    label: s.submitTripRequest,
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 14),
                  // Fixed spacing above bottom nav/safe area (vs. tight Figma frame)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppTheme.infoInk,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            s.openDemandNote,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.infoInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppTheme.inkSecondary,
      ),
    );
  }
}
