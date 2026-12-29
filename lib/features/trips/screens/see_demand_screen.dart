import 'package:flutter/material.dart';

import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_retry_view.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/safar_top_bar.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';
import 'request_trip_screen.dart';

/// Displays anonymized existing passenger demand grouped by corridor,
/// Ethiopian calendar day (`today..+2`), and 2-hour `EAT` time window.
class SeeDemandScreen extends StatefulWidget {
  final TripService? tripService;
  final LocaleController localeController;
  final List<RouteModel> routes;
  final String? initialOrigin;
  final String? initialDestination;

  const SeeDemandScreen({
    super.key,
    required this.localeController,
    this.tripService,
    this.routes = const [],
    this.initialOrigin,
    this.initialDestination,
  });

  @override
  State<SeeDemandScreen> createState() => _SeeDemandScreenState();
}

class _SeeDemandScreenState extends State<SeeDemandScreen> {
  static const List<({String key, String label})> _timeWindows = [
    (key: '06-08', label: '06:00–08:00'),
    (key: '08-10', label: '08:00–10:00'),
    (key: '10-12', label: '10:00–12:00'),
    (key: '12-14', label: '12:00–14:00'),
    (key: '14-16', label: '14:00–16:00'),
    (key: '16-18', label: '16:00–18:00'),
    (key: '18-20', label: '18:00–20:00'),
    (key: '20-22', label: '20:00–22:00'),
  ];

  String? _selectedOrigin; // null = Any
  String? _selectedDestination; // null = Any
  String? _selectedDateEat; // null = all 3 days
  String? _selectedWindow; // null = all windows
  List<RouteModel> _routes = const [];
  List<DemandSummaryModel> _items = const [];
  bool _loading = false;
  String? _error;

  DateTime _nowEat() => DateTime.now().toUtc().add(const Duration(hours: 3));

  String _formatDateEat(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _shortDayLabel(int offsetDays, DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final datePart = '${months[dt.month - 1]} ${dt.day}';
    if (offsetDays == 0) return 'Today · $datePart';
    if (offsetDays == 1) return 'Tomorrow · $datePart';
    return datePart;
  }

  String _prettyWindow(String key, String fallback) {
    for (final w in _timeWindows) {
      if (w.key == key) return '${w.label} EAT';
    }
    return fallback.isNotEmpty ? '$fallback EAT' : key;
  }

  @override
  void initState() {
    super.initState();
    _routes = widget.routes;
    _selectedOrigin = widget.initialOrigin?.trim().isNotEmpty == true
        ? widget.initialOrigin!.trim()
        : null;
    _selectedDestination = widget.initialDestination?.trim().isNotEmpty == true
        ? widget.initialDestination!.trim()
        : null;
    if (_routes.isEmpty && widget.tripService != null) {
      _loadRoutes();
    }
    _load();
  }

  Future<void> _loadRoutes() async {
    try {
      final fetched = await widget.tripService?.fetchRoutes() ?? const [];
      if (!mounted || fetched.isEmpty) return;
      setState(() => _routes = fetched);
    } catch (_) {
      // Keep current filter state.
    }
  }

  List<String> _cities({required bool isOrigin}) {
    final set = _routes
        .map((r) => (isOrigin ? r.origin : r.destination).trim())
        .where((c) => c.isNotEmpty)
        .toSet();
    final current = isOrigin ? _selectedOrigin : _selectedDestination;
    if (current != null && current.isNotEmpty) set.add(current);
    return set.toList()..sort();
  }

  void _swapCorridor() {
    setState(() {
      final prev = _selectedOrigin;
      _selectedOrigin = _selectedDestination;
      _selectedDestination = prev;
    });
    _load();
  }

  Future<void> _load() async {
    final service = widget.tripService;
    if (service == null || service.apiClient == null) {
      setState(() {
        _items = const [];
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await service.fetchDemandSummary(
        dateEat: _selectedDateEat,
        timeWindow: _selectedWindow,
        origin: _selectedOrigin,
        destination: _selectedDestination,
      );
      if (!mounted) return;
      setState(() => _items = res);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openJoinDemand({DemandSummaryModel? item}) {
    final initialDate = item != null ? DateTime.tryParse(item.dateEat) : null;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RequestTripScreen(
          localeController: widget.localeController,
          tripService: widget.tripService,
          routes: _routes,
          initialOrigin: item?.origin ?? _selectedOrigin,
          initialDestination: item?.destination ?? _selectedDestination,
          initialDate: initialDate,
          timeLabel: item?.timeWindowKey,
        ),
      ),
    ).then((_) {
      if (mounted) _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final eatNow = _nowEat();
    final today = DateTime(eatNow.year, eatNow.month, eatNow.day);

    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final s = widget.localeController.strings;
        final locale = widget.localeController.locale;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: SafarTopBar(
            showBack: true,
            title: 'See Demand',
            activeLocale: locale,
            onLocaleChanged: widget.localeController.setLocale,
          ),
          body: RefreshIndicator(
            color: AppTheme.primaryTeal,
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('from-$_selectedOrigin'),
                        initialValue: _selectedOrigin,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'From',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Any', overflow: TextOverflow.ellipsis),
                          ),
                          ..._cities(isOrigin: true).map(
                            (city) => DropdownMenuItem<String?>(
                              value: city,
                              child:
                                  Text(city, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedOrigin = val);
                          _load();
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: IconButton(
                        tooltip: 'Swap origin and destination',
                        onPressed: _swapCorridor,
                        icon: const Icon(
                          Icons.swap_horiz_rounded,
                          color: AppTheme.primaryTeal,
                        ),
                      ),
                    ),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('to-$_selectedDestination'),
                        initialValue: _selectedDestination,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'To',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Any', overflow: TextOverflow.ellipsis),
                          ),
                          ..._cities(isOrigin: false).map(
                            (city) => DropdownMenuItem<String?>(
                              value: city,
                              child:
                                  Text(city, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedDestination = val);
                          _load();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Day (next 2 days)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChipItem(
                        label: 'All days',
                        selected: _selectedDateEat == null,
                        onTap: () {
                          setState(() => _selectedDateEat = null);
                          _load();
                        },
                      ),
                      ...List.generate(3, (offset) {
                        final dt = today.add(Duration(days: offset));
                        final iso = _formatDateEat(dt);
                        return _FilterChipItem(
                          label: _shortDayLabel(offset, dt),
                          selected: _selectedDateEat == iso,
                          onTap: () {
                            setState(() => _selectedDateEat = iso);
                            _load();
                          },
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '2-hour window (EAT)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChipItem(
                        label: 'All windows',
                        selected: _selectedWindow == null,
                        onTap: () {
                          setState(() => _selectedWindow = null);
                          _load();
                        },
                      ),
                      ..._timeWindows.map(
                        (w) => _FilterChipItem(
                          label: w.label,
                          selected: _selectedWindow == w.key,
                          onTap: () {
                            setState(() => _selectedWindow = w.key);
                            _load();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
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
                if (_loading && _items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: LoadingIndicator(message: s.loading),
                  )
                else if (_items.isEmpty)
                  EmptyRetryView(
                    icon: Icons.groups_outlined,
                    title: 'No demand yet for this window',
                    message: 'Be the first passenger to request a trip in this time range.',
                    actionLabel: s.submitTripRequest,
                    onAction: _openJoinDemand,
                  )
                else
                  ..._items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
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
                                      '${item.origin} → ${item.destination}',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.inkPrimary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryTeal
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${item.totalSeatsRequested} ${item.totalSeatsRequested == 1 ? 'seat' : 'seats'}',
                                      style: AppTheme.tabular(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primaryTeal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (item.originStationName.isNotEmpty ||
                                  item.destinationStationName.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${item.originStationName} → ${item.destinationStationName}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.inkSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.schedule_rounded,
                                    size: 16,
                                    color: AppTheme.inkSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${item.dateEat} · ${_prettyWindow(item.timeWindowKey, item.timeWindowLabel)}',
                                      style: AppTheme.tabular(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${item.requestCount} ${item.requestCount == 1 ? 'request' : 'requests'} · ${item.fareEtb} ETB',
                                    style: AppTheme.tabular(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.inkSecondary,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _openJoinDemand(item: item),
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text(
                                      'Join demand',
                                      style: TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.primaryTeal,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(
          label,
          style: AppTheme.tabular(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? AppTheme.primaryTeal : AppTheme.inkSecondary,
          ),
        ),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: AppTheme.primaryTeal.withValues(alpha: 0.14),
        side: BorderSide(
          color: selected ? AppTheme.primaryTeal : AppTheme.borderSlate,
        ),
        showCheckmark: false,
      ),
    );
  }
}
