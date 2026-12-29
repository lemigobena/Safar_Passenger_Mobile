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
  static const int _maxDaysAhead = 2;
  static const List<({String key, int startHour, int endHour, String label})>
      _timeWindows = [
    (key: '06-08', startHour: 6, endHour: 8, label: '06:00–08:00'),
    (key: '08-10', startHour: 8, endHour: 10, label: '08:00–10:00'),
    (key: '10-12', startHour: 10, endHour: 12, label: '10:00–12:00'),
    (key: '12-14', startHour: 12, endHour: 14, label: '12:00–14:00'),
    (key: '14-16', startHour: 14, endHour: 16, label: '14:00–16:00'),
    (key: '16-18', startHour: 16, endHour: 18, label: '16:00–18:00'),
    (key: '18-20', startHour: 18, endHour: 20, label: '18:00–20:00'),
    (key: '20-22', startHour: 20, endHour: 22, label: '20:00–22:00'),
  ];

  late final TextEditingController _originCtrl;
  late final TextEditingController _destinationCtrl;
  late DateTime _selectedDate;
  late String _selectedWindowKey;
  int _seatsNeeded = 1;
  RouteModel? _selectedRoute;
  bool _isSubmitting = false;
  bool _submitted = false;
  String? _error;

  DateTime get _todayLocal {
    final now = _nowEat();
    return DateTime(now.year, now.month, now.day);
  }

  /// Current wall-clock time in Ethiopian Time (EAT, UTC+3).
  DateTime _nowEat() => DateTime.now().toUtc().add(const Duration(hours: 3));

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isWindowExpiredForDate(DateTime date, int endHour) {
    final now = _nowEat();
    if (!_isSameDay(date, _todayLocal)) return false;
    return now.hour >= endHour;
  }

  String? _firstAvailableWindowKey(DateTime date) {
    for (final w in _timeWindows) {
      if (!_isWindowExpiredForDate(date, w.endHour)) {
        return w.key;
      }
    }
    return null;
  }

  String _windowLabelForKey(String key) {
    for (final w in _timeWindows) {
      if (w.key == key) return w.label;
    }
    return key;
  }

  @override
  void initState() {
    super.initState();
    final today = _todayLocal;
    final maxDate = today.add(const Duration(days: _maxDaysAhead));
    var initial = widget.initialDate != null
        ? DateTime(
            widget.initialDate!.year,
            widget.initialDate!.month,
            widget.initialDate!.day,
          )
        : today;
    if (initial.isBefore(today)) initial = today;
    if (initial.isAfter(maxDate)) initial = maxDate;

    final firstToday = _firstAvailableWindowKey(initial);
    if (firstToday == null && initial.isBefore(maxDate)) {
      initial = initial.add(const Duration(days: 1));
    }

    final preselectedWindow = widget.timeLabel != null &&
            _timeWindows.any((w) =>
                w.key == widget.timeLabel &&
                !_isWindowExpiredForDate(initial, w.endHour))
        ? widget.timeLabel
        : null;

    _selectedDate = initial;
    _selectedWindowKey = preselectedWindow ??
        _firstAvailableWindowKey(_selectedDate) ??
        _timeWindows.first.key;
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

  void _selectDate(DateTime date) {
    final nextWindow = _firstAvailableWindowKey(date);
    setState(() {
      _selectedDate = date;
      _error = null;
      final current = _timeWindows.firstWhere(
        (w) => w.key == _selectedWindowKey,
        orElse: () => _timeWindows.first,
      );
      if (_isWindowExpiredForDate(date, current.endHour) && nextWindow != null) {
        _selectedWindowKey = nextWindow;
      }
    });
  }

  String _formatShortDayLabel(DateTime dt, int offsetDays) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final datePart = '${months[dt.month - 1]} ${dt.day}';
    if (offsetDays == 0) return 'Today · $datePart';
    if (offsetDays == 1) return 'Tomorrow · $datePart';
    return datePart;
  }

  String _formatWindow(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} · ${_windowLabelForKey(_selectedWindowKey)} EAT';
  }

  Future<void> _submit() async {
    final s = widget.localeController.strings;
    final route = _selectedRoute ?? _matchRoute();

    final currentWindow = _timeWindows.firstWhere(
      (w) => w.key == _selectedWindowKey,
      orElse: () => _timeWindows.first,
    );
    if (_isWindowExpiredForDate(_selectedDate, currentWindow.endHour)) {
      setState(() {
        _error = 'All 2-hour windows for today have passed. Please choose tomorrow or the next day.';
      });
      return;
    }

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
        timeWindow: _selectedWindowKey,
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
                  _FieldLabel('${s.preferredDateTimeWindow} (up to 2 days ahead)'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(_maxDaysAhead + 1, (offset) {
                      final day = _todayLocal.add(Duration(days: offset));
                      final isSelected = _isSameDay(day, _selectedDate);
                      final allPassed = _firstAvailableWindowKey(day) == null;
                      return ChoiceChip(
                        label: Text(_formatShortDayLabel(day, offset)),
                        selected: isSelected,
                        onSelected: allPassed ? null : (_) => _selectDate(day),
                        selectedColor:
                            AppTheme.primaryTeal.withValues(alpha: 0.14),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: allPassed
                              ? AppTheme.inkMuted
                              : (isSelected
                                  ? AppTheme.primaryTeal
                                  : AppTheme.inkSecondary),
                        ),
                        side: BorderSide(
                          color: isSelected
                              ? AppTheme.primaryTeal
                              : AppTheme.borderSlate,
                        ),
                        showCheckmark: false,
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  const _FieldLabel('2-hour time window (EAT)'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _timeWindows.map((w) {
                      final disabled =
                          _isWindowExpiredForDate(_selectedDate, w.endHour);
                      final isSelected =
                          !disabled && _selectedWindowKey == w.key;
                      return ChoiceChip(
                        label: Text(
                          w.label,
                          style: AppTheme.tabular(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: disabled
                                ? AppTheme.inkMuted
                                : (isSelected
                                    ? AppTheme.primaryTeal
                                    : AppTheme.inkSecondary),
                          ),
                        ),
                        selected: isSelected,
                        onSelected: disabled
                            ? null
                            : (_) => setState(() {
                                  _selectedWindowKey = w.key;
                                  _error = null;
                                }),
                        selectedColor:
                            AppTheme.primaryTeal.withValues(alpha: 0.14),
                        side: BorderSide(
                          color: isSelected
                              ? AppTheme.primaryTeal
                              : AppTheme.borderSlate,
                        ),
                        showCheckmark: false,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                      border: Border.all(color: AppTheme.borderSlate),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: AppTheme.primaryTeal,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _formatWindow(_selectedDate),
                            style: AppTheme.tabular(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.inkPrimary,
                            ),
                          ),
                        ),
                      ],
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
