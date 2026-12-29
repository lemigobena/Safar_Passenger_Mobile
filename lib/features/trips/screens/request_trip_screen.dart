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
  List<RouteModel> _routes = const [];
  String? _selectedOriginTerminal;
  String? _selectedDestinationTerminal;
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
    _routes = widget.routes;
    _originCtrl = TextEditingController(
      text: widget.initialOrigin ?? 'Addis Ababa',
    );
    _destinationCtrl = TextEditingController(
      text: widget.initialDestination ?? 'Bahir Dar',
    );
    _syncDefaultsFromRoutes();
    if (_routes.isEmpty && widget.tripService != null) {
      _loadRoutesIfNeeded();
    }
  }

  Future<void> _loadRoutesIfNeeded() async {
    try {
      final fetched = await widget.tripService?.fetchRoutes() ?? const [];
      if (!mounted || fetched.isEmpty) return;
      setState(() {
        _routes = fetched;
        _syncDefaultsFromRoutes();
      });
    } catch (_) {
      // Keep offline text-field fallback.
    }
  }

  String _normalizeCity(String raw) {
    final idx = raw.indexOf('(');
    return (idx > 0 ? raw.substring(0, idx) : raw).trim();
  }

  List<String> _cities({required bool isOrigin}) {
    final set = _routes
        .map((r) => (isOrigin ? r.origin : r.destination).trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return set;
  }

  List<String> _terminalsForCity(String cityValue, {required bool isOrigin}) {
    final city = _normalizeCity(cityValue).toLowerCase();
    if (city.isEmpty) return const [];
    final set = <String>{};
    for (final r in _routes) {
      final rCity = (isOrigin ? r.origin : r.destination).trim().toLowerCase();
      final station =
          (isOrigin ? r.originStationName : r.destinationStationName).trim();
      if (rCity == city && station.isNotEmpty) {
        set.add(station);
      }
    }
    return set.toList()..sort();
  }

  String _shortTerminalLabel(String fullName) {
    final stripped = fullName
        .replaceFirst(RegExp(r'\s+(Bus\s+)?Terminal$', caseSensitive: false), '')
        .trim();
    return stripped.isNotEmpty ? stripped : fullName;
  }

  void _syncDefaultsFromRoutes() {
    if (_routes.isEmpty) {
      _selectedRoute = null;
      return;
    }

    final originCity = _normalizeCity(_originCtrl.text);
    final destCity = _normalizeCity(_destinationCtrl.text);

    // Preserve explicit terminal hint from parenthesized origin like "Addis Ababa (Mercato)".
    final hintMatch = RegExp(r'\(([^)]+)\)').firstMatch(_originCtrl.text);
    final originHint = hintMatch?.group(1)?.trim().toLowerCase();

    final originCities = _cities(isOrigin: true);
    if (!originCities.any((c) => c.toLowerCase() == originCity.toLowerCase()) &&
        originCities.isNotEmpty) {
      _originCtrl.text = originCities.first;
    }
    final destCities = _cities(isOrigin: false);
    if (!destCities.any((c) => c.toLowerCase() == destCity.toLowerCase()) &&
        destCities.isNotEmpty) {
      _destinationCtrl.text = destCities.first;
    }

    final originTerminals =
        _terminalsForCity(_originCtrl.text, isOrigin: true);
    if (_selectedOriginTerminal == null ||
        !originTerminals.contains(_selectedOriginTerminal)) {
      _selectedOriginTerminal = originHint != null
          ? originTerminals.cast<String?>().firstWhere(
                (t) => t != null && t.toLowerCase().contains(originHint),
                orElse: () =>
                    originTerminals.isNotEmpty ? originTerminals.first : null,
              )
          : (originTerminals.isNotEmpty ? originTerminals.first : null);
    }

    final destTerminals =
        _terminalsForCity(_destinationCtrl.text, isOrigin: false);
    if (_selectedDestinationTerminal == null ||
        !destTerminals.contains(_selectedDestinationTerminal)) {
      _selectedDestinationTerminal =
          destTerminals.isNotEmpty ? destTerminals.first : null;
    }

    _selectedRoute = _matchRoute();
  }

  @override
  void dispose() {
    _originCtrl.dispose();
    _destinationCtrl.dispose();
    super.dispose();
  }

  RouteModel? _matchRoute() {
    if (_routes.isEmpty) return null;
    final o = _normalizeCity(_originCtrl.text).toLowerCase();
    final d = _normalizeCity(_destinationCtrl.text).toLowerCase();
    final ot = _selectedOriginTerminal?.trim().toLowerCase();
    final dt = _selectedDestinationTerminal?.trim().toLowerCase();

    for (final r in _routes) {
      final originCityOk = r.origin.trim().toLowerCase() == o;
      final destCityOk = r.destination.trim().toLowerCase() == d;
      final originTermOk = ot == null ||
          ot.isEmpty ||
          r.originStationName.trim().toLowerCase() == ot;
      final destTermOk = dt == null ||
          dt.isEmpty ||
          r.destinationStationName.trim().toLowerCase() == dt;
      if (originCityOk && destCityOk && originTermOk && destTermOk) {
        return r;
      }
    }
    return null;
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
    if (service == null || service.apiClient == null) {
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

    if (route == null) {
      setState(() {
        _error = 'No active route found for the selected terminals. Please choose another terminal or city.';
      });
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
                  if (_routes.isNotEmpty) ...[
                    _FieldLabel(s.originStation),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _cities(isOrigin: true).firstWhere(
                        (c) =>
                            c.toLowerCase() ==
                            _normalizeCity(_originCtrl.text).toLowerCase(),
                        orElse: () => _cities(isOrigin: true).first,
                      ),
                      items: _cities(isOrigin: true)
                          .map(
                            (city) => DropdownMenuItem(
                              value: city,
                              child: Text(city),
                            ),
                          )
                          .toList(),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.trip_origin_rounded, size: 18),
                      ),
                      onChanged: (city) {
                        if (city == null) return;
                        setState(() {
                          _originCtrl.text = city;
                          final terms =
                              _terminalsForCity(city, isOrigin: true);
                          _selectedOriginTerminal =
                              terms.isNotEmpty ? terms.first : null;
                          _selectedRoute = _matchRoute();
                          _error = null;
                        });
                      },
                    ),
                    if (_terminalsForCity(_originCtrl.text, isOrigin: true)
                            .length >=
                        2) ...[
                      const SizedBox(height: 8),
                      const _FieldLabel('Origin terminal'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            _terminalsForCity(_originCtrl.text, isOrigin: true)
                                .map((term) {
                          final isSelected = _selectedOriginTerminal == term;
                          return ChoiceChip(
                            label: Text(
                              _shortTerminalLabel(term),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? AppTheme.primaryTeal
                                    : AppTheme.inkSecondary,
                              ),
                            ),
                            selected: isSelected,
                            onSelected: (_) => setState(() {
                              _selectedOriginTerminal = term;
                              _selectedRoute = _matchRoute();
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
                    ],
                    const SizedBox(height: 14),
                    _FieldLabel(s.destination),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _cities(isOrigin: false).firstWhere(
                        (c) =>
                            c.toLowerCase() ==
                            _normalizeCity(_destinationCtrl.text).toLowerCase(),
                        orElse: () => _cities(isOrigin: false).first,
                      ),
                      items: _cities(isOrigin: false)
                          .map(
                            (city) => DropdownMenuItem(
                              value: city,
                              child: Text(city),
                            ),
                          )
                          .toList(),
                      decoration: const InputDecoration(
                        prefixIcon:
                            Icon(Icons.location_on_outlined, size: 19),
                      ),
                      onChanged: (city) {
                        if (city == null) return;
                        setState(() {
                          _destinationCtrl.text = city;
                          final terms =
                              _terminalsForCity(city, isOrigin: false);
                          _selectedDestinationTerminal =
                              terms.isNotEmpty ? terms.first : null;
                          _selectedRoute = _matchRoute();
                          _error = null;
                        });
                      },
                    ),
                    if (_terminalsForCity(_destinationCtrl.text,
                                isOrigin: false)
                            .length >=
                        2) ...[
                      const SizedBox(height: 8),
                      const _FieldLabel('Destination terminal'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _terminalsForCity(_destinationCtrl.text,
                                isOrigin: false)
                            .map((term) {
                          final isSelected =
                              _selectedDestinationTerminal == term;
                          return ChoiceChip(
                            label: Text(
                              _shortTerminalLabel(term),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? AppTheme.primaryTeal
                                    : AppTheme.inkSecondary,
                              ),
                            ),
                            selected: isSelected,
                            onSelected: (_) => setState(() {
                              _selectedDestinationTerminal = term;
                              _selectedRoute = _matchRoute();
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
                    ],
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: _selectedRoute != null
                            ? AppTheme.tealSoft.withValues(alpha: 0.45)
                            : AppTheme.dangerBg,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusControl),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _selectedRoute != null
                                ? Icons.route_outlined
                                : Icons.error_outline_rounded,
                            size: 17,
                            color: _selectedRoute != null
                                ? AppTheme.primaryTeal
                                : AppTheme.dangerInk,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedRoute != null
                                  ? '${_selectedRoute!.originStationName} → ${_selectedRoute!.destinationStationName} · ${_selectedRoute!.officialFareEtb} ETB'
                                  : 'No active route for this terminal pair.',
                              style: AppTheme.tabular(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _selectedRoute != null
                                    ? AppTheme.primaryTeal
                                    : AppTheme.dangerInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    _FieldLabel(s.originStation),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _originCtrl,
                      onChanged: (_) =>
                          setState(() => _selectedRoute = _matchRoute()),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.trip_origin_rounded, size: 18),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _FieldLabel(s.destination),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _destinationCtrl,
                      onChanged: (_) =>
                          setState(() => _selectedRoute = _matchRoute()),
                      decoration: const InputDecoration(
                        prefixIcon:
                            Icon(Icons.location_on_outlined, size: 19),
                      ),
                    ),
                  ],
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
