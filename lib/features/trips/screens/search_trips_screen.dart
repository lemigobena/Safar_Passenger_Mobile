import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_retry_view.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/ussd_offline_banner.dart';
import '../../reservations/screens/seat_selection_screen.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';
import '../widgets/trip_timeline_card.dart';
import '../widgets/ussd_fallback_sheet.dart';
import 'request_trip_screen.dart';
import 'see_demand_screen.dart';
import 'trip_details_screen.dart';

/// `Passenger / 03 Search Trips` screen with corridor pickers, date picker,
/// `*842#` banner, `Card/TripTimeline` results, offline cache banner, and
/// empty-state routing to `07 Request a Trip`.
class SearchTripsScreen extends StatefulWidget {
  final void Function(String route, int seatNo, int amountEtb) onBooked;
  final TripService? tripService;
  final LocaleController? localeController;
  final ValueChanged<TripModel>? onSelectTrip;
  final String? defaultPhone;

  const SearchTripsScreen({
    super.key,
    required this.onBooked,
    this.tripService,
    this.localeController,
    this.onSelectTrip,
    this.defaultPhone,
  });

  @override
  State<SearchTripsScreen> createState() => _SearchTripsScreenState();
}

class _SearchTripsScreenState extends State<SearchTripsScreen> {
  static const List<String> _fallbackOrigins = [
    'Addis Ababa',
    'Hawassa',
    'Adama',
    'Bahir Dar',
  ];

  static const List<String> _fallbackDestinations = [
    'Hawassa',
    'Adama',
    'Bahir Dar',
    'Jimma',
    'Mekelle',
    'Dire Dawa',
  ];

  late final LocaleController _fallbackLocale = LocaleController();
  LocaleController get _localeCtrl => widget.localeController ?? _fallbackLocale;

  String _origin = 'Addis Ababa';
  String _destination = '';
  String? _selectedOriginTerminal;
  String? _selectedDestinationTerminal;
  String _vehicleFilter = 'all'; // 'all', 'coach', 'minibus'
  DateTime? _selectedDate;
  List<RouteModel> _routes = const [];
  List<TripModel> _trips = TripService.mockTrips;
  bool _isLoading = false;
  bool _isOffline = false;
  DateTime? _syncedAt;

  @override
  void initState() {
    super.initState();
    if (widget.tripService != null) {
      _loadInitial();
    } else {
      _trips = _filterTrips(TripService.mockTrips);
    }
  }

  Future<void> _loadInitial() async {
    await Future.wait([_fetchRoutes(), _search()]);
  }

  Future<void> _fetchRoutes() async {
    try {
      final routes = await widget.tripService?.fetchRoutes() ?? const [];
      if (mounted && routes.isNotEmpty) {
        setState(() => _routes = routes);
      }
    } catch (_) {
      // Fall back to preset Ethiopian corridors when offline.
    }
  }

  Future<void> _search() async {
    final service = widget.tripService;
    if (service == null) {
      setState(() => _trips = _filterTrips(TripService.mockTrips));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final originQuery =
          _selectedOriginTerminal ?? _normalizeCityQuery(_origin);
      final destQuery =
          _selectedDestinationTerminal ?? _normalizeCityQuery(_destination);
      final res = await service.searchTrips(
        origin: originQuery.isEmpty ? null : originQuery,
        destination: destQuery.isEmpty ? null : destQuery,
        date: _selectedDate,
      );
      if (!mounted) return;
      setState(() {
        _trips = res.trips;
        _isOffline = res.isOffline;
        _syncedAt = res.syncedAt;
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _normalizeCityQuery(String value) {
    final idx = value.indexOf('(');
    return (idx > 0 ? value.substring(0, idx) : value).trim();
  }

  List<String> _terminalsForCity(String cityValue, {required bool isOrigin}) {
    final city = _normalizeCityQuery(cityValue).toLowerCase();
    if (city.isEmpty) return const [];
    final names = <String>{};
    for (final r in _routes) {
      final rCity = (isOrigin ? r.origin : r.destination).trim().toLowerCase();
      final station = (isOrigin ? r.originStationName : r.destinationStationName).trim();
      if (rCity == city && station.isNotEmpty) {
        names.add(station);
      }
    }
    if (names.length < 2) {
      for (final t in _trips) {
        final tCity = (isOrigin ? t.origin : t.destination).trim().toLowerCase();
        final station = (isOrigin ? t.originStationName : t.destinationStationName).trim();
        if (tCity == city && station.isNotEmpty) {
          names.add(station);
        }
      }
    }
    return names.toList()..sort();
  }

  String _shortTerminalLabel(String fullName) {
    final stripped = fullName
        .replaceFirst(RegExp(r'\s+(Bus\s+)?Terminal$', caseSensitive: false), '')
        .trim();
    return stripped.isNotEmpty ? stripped : fullName;
  }

  List<TripModel> _applyVehicleFilter(List<TripModel> source) {
    if (_vehicleFilter == 'coach') {
      return source.where((t) => t.isCoach).toList();
    }
    if (_vehicleFilter == 'minibus') {
      return source.where((t) => !t.isCoach).toList();
    }
    return source;
  }

  List<TripModel> _filterTrips(List<TripModel> source) {
    final o = (_selectedOriginTerminal ?? _normalizeCityQuery(_origin)).toLowerCase();
    final d = (_selectedDestinationTerminal ?? _normalizeCityQuery(_destination)).toLowerCase();
    final matched = source.where((t) {
      final originOk = o.isEmpty ||
          t.origin.toLowerCase().contains(o) ||
          t.originStationName.toLowerCase().contains(o);
      final destOk = d.isEmpty ||
          t.destination.toLowerCase().contains(d) ||
          t.destinationStationName.toLowerCase().contains(d);
      return originOk && destOk;
    }).toList();
    return _applyVehicleFilter(matched);
  }

  void _swapCorridor() {
    setState(() {
      final prevOrigin = _origin;
      final prevOriginTerminal = _selectedOriginTerminal;
      _origin = _destination;
      _destination = prevOrigin;
      _selectedOriginTerminal = _selectedDestinationTerminal;
      _selectedDestinationTerminal = prevOriginTerminal;
    });
    _search();
  }

  Future<void> _pickCorridor({required bool isOrigin}) async {
    final s = _localeCtrl.strings;
    final options = <String>{
      ...( _routes.isNotEmpty
          ? _routes.map((r) => isOrigin ? r.origin : r.destination)
          : (isOrigin ? _fallbackOrigins : _fallbackDestinations)),
    }.where((c) => c.trim().isNotEmpty).toList()
      ..sort();

    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: [
            Text(
              isOrigin ? s.originStation : s.destination,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.clear_all_rounded, color: AppTheme.inkSecondary),
              title: const Text('Any'),
              onTap: () => Navigator.of(ctx).pop(''),
            ),
            ...options.map(
              (city) => ListTile(
                leading: Icon(
                  isOrigin
                      ? Icons.trip_origin_rounded
                      : Icons.location_on_outlined,
                  color: AppTheme.primaryTeal,
                ),
                title: Text(city, style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.of(ctx).pop(city),
              ),
            ),
          ],
        ),
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        if (isOrigin) {
          _origin = picked;
          _selectedOriginTerminal = null;
        } else {
          _destination = picked;
          _selectedDestinationTerminal = null;
        }
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  String _formatDateLabel(DateTime? dt) {
    final target = dt ?? DateTime.now();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final now = DateTime.now();
    final isToday = target.year == now.year &&
        target.month == now.month &&
        target.day == now.day;
    final dateStr = '${months[target.month - 1]} ${target.day}, ${target.year}';
    return isToday ? 'Today, $dateStr' : dateStr;
  }

  String _formatSyncClock(DateTime? dt) {
    if (dt == null) return '--:--';
    final l = dt.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  void _openTrip(TripModel trip) {
    final external = widget.onSelectTrip;
    if (external != null) {
      external(trip);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripDetailsScreen(
          trip: trip,
          localeController: _localeCtrl,
          tripService: widget.tripService,
          onSelectSeat: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SeatSelectionScreen(
                  trip: trip,
                  onConfirm: (seatNo) {
                    widget.onBooked(
                      '${trip.origin} → ${trip.destination}',
                      seatNo,
                      trip.fareEtb,
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openRequestTrip() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RequestTripScreen(
          localeController: _localeCtrl,
          tripService: widget.tripService,
          routes: _routes,
          initialOrigin: _origin.isNotEmpty ? _origin : null,
          initialDestination: _destination.isNotEmpty ? _destination : null,
          initialDate: _selectedDate,
        ),
      ),
    );
  }

  void _openSeeDemand() {
    final origin = _normalizeCityQuery(_origin);
    final dest = _normalizeCityQuery(_destination);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SeeDemandScreen(
          localeController: _localeCtrl,
          tripService: widget.tripService,
          routes: _routes,
          initialOrigin: origin.isNotEmpty ? origin : null,
          initialDestination: dest.isNotEmpty ? dest : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _localeCtrl,
      builder: (context, _) {
        final s = _localeCtrl.strings;
        final originTerminals = _terminalsForCity(_origin, isOrigin: true);
        final destTerminals = _terminalsForCity(_destination, isOrigin: false);
        final displayedTrips = _applyVehicleFilter(_trips);

        return RefreshIndicator(
          color: AppTheme.primaryTeal,
          onRefresh: _search,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              UssdOfflineBanner(
                text: s.offlineDialUssdCompact,
                onTap: () => showUssdFallbackSheet(
                  context: context,
                  strings: s,
                  tripService: widget.tripService,
                  defaultPhone: widget.defaultPhone,
                ),
              ),
              if (_isOffline) ...[
                const SizedBox(height: 10),
                UssdOfflineBanner(
                  variant: UssdBannerVariant.amberSync,
                  text: s.offlineSynced(_formatSyncClock(_syncedAt)),
                  trailingText: s.cachedLabel,
                  onTap: _search,
                ),
              ],
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              s.findIntercityTrip,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.inkPrimary,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _openSeeDemand,
                            icon: const Icon(Icons.groups_outlined, size: 17),
                            label: const Text(
                              'See Demand',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.primaryTeal,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: _PickerBox(
                              label: s.originStation,
                              value: _origin.isEmpty ? 'Any origin' : _origin,
                              onTap: () => _pickCorridor(isOrigin: true),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 8, bottom: 2),
                            child: IconButton.outlined(
                              tooltip: 'Swap origin and destination',
                              onPressed: _swapCorridor,
                              style: IconButton.styleFrom(
                                minimumSize: const Size(44, 48),
                                side: const BorderSide(color: AppTheme.borderSlate),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.radiusControl),
                                ),
                              ),
                              icon: const Icon(
                                Icons.swap_vert_rounded,
                                color: AppTheme.primaryTeal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _PickerBox(
                        label: s.destination,
                        value: _destination.isEmpty
                            ? 'Any destination'
                            : _destination,
                        onTap: () => _pickCorridor(isOrigin: false),
                      ),
                      const SizedBox(height: 10),
                      _PickerBox(
                        label: s.travelDate,
                        value: _formatDateLabel(_selectedDate),
                        trailing: const Icon(
                          Icons.calendar_today_outlined,
                          size: 16,
                          color: AppTheme.inkSecondary,
                        ),
                        onTap: _pickDate,
                      ),
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: s.searchTrips,
                        isLoading: _isLoading,
                        onPressed: _search,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (originTerminals.length >= 2) ...[
                _TerminalChipRow(
                  label: '${_normalizeCityQuery(_origin)} terminal',
                  terminals: originTerminals,
                  selectedTerminal: _selectedOriginTerminal,
                  shortLabel: _shortTerminalLabel,
                  onSelected: (terminal) {
                    setState(() => _selectedOriginTerminal = terminal);
                    _search();
                  },
                ),
                const SizedBox(height: 8),
              ],
              if (destTerminals.length >= 2) ...[
                _TerminalChipRow(
                  label: '${_normalizeCityQuery(_destination)} terminal',
                  terminals: destTerminals,
                  selectedTerminal: _selectedDestinationTerminal,
                  shortLabel: _shortTerminalLabel,
                  onSelected: (terminal) {
                    setState(() => _selectedDestinationTerminal = terminal);
                    _search();
                  },
                ),
                const SizedBox(height: 8),
              ],
              _VehicleChipRow(
                selected: _vehicleFilter,
                onSelected: (value) => setState(() => _vehicleFilter = value),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.tripsCount(displayedTrips.length),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      s.officialMolFares,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_isLoading && displayedTrips.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: LoadingIndicator(message: s.loading),
                )
              else if (displayedTrips.isEmpty)
                EmptyRetryView(
                  icon: Icons.directions_bus_outlined,
                  title: s.noTripsFound,
                  message: s.requestTripSubtitle,
                  actionLabel: s.requestTripSubtitle,
                  onAction: _openRequestTrip,
                )
              else
                ...displayedTrips.map(
                  (trip) => TripTimelineCard(
                    trip: trip,
                    strings: AppStrings(_localeCtrl.locale),
                    onTap: () => _openTrip(trip),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PickerBox extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback onTap;

  const _PickerBox({
    required this.label,
    required this.value,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondary,
          ),
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusControl),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.canvasBg,
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              border: Border.all(color: AppTheme.borderSlate),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TerminalChipRow extends StatelessWidget {
  final String label;
  final List<String> terminals;
  final String? selectedTerminal;
  final String Function(String) shortLabel;
  final ValueChanged<String?> onSelected;

  const _TerminalChipRow({
    required this.label,
    required this.terminals,
    required this.selectedTerminal,
    required this.shortLabel,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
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
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: selectedTerminal == null,
                  onSelected: (_) => onSelected(null),
                  selectedColor: AppTheme.primaryTeal.withValues(alpha: 0.14),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selectedTerminal == null
                        ? AppTheme.primaryTeal
                        : AppTheme.inkSecondary,
                  ),
                  side: BorderSide(
                    color: selectedTerminal == null
                        ? AppTheme.primaryTeal
                        : AppTheme.borderSlate,
                  ),
                  showCheckmark: false,
                ),
              ),
              ...terminals.map((name) {
                final isSelected = selectedTerminal == name;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Tooltip(
                    message: name,
                    child: ChoiceChip(
                      label: Text(shortLabel(name)),
                      selected: isSelected,
                      onSelected: (_) => onSelected(isSelected ? null : name),
                      selectedColor: AppTheme.primaryTeal.withValues(alpha: 0.14),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? AppTheme.primaryTeal
                            : AppTheme.inkSecondary,
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? AppTheme.primaryTeal
                            : AppTheme.borderSlate,
                      ),
                      showCheckmark: false,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _VehicleChipRow extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;

  const _VehicleChipRow({
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    const items = [
      ('all', 'All vehicles', Icons.apps_rounded),
      ('coach', 'Coach', Icons.directions_bus_outlined),
      ('minibus', 'Minibus', Icons.airport_shuttle_outlined),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((item) {
          final isSelected = selected == item.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              avatar: Icon(
                item.$3,
                size: 16,
                color: isSelected ? AppTheme.primaryTeal : AppTheme.inkSecondary,
              ),
              label: Text(item.$2),
              selected: isSelected,
              onSelected: (_) => onSelected(item.$1),
              selectedColor: AppTheme.primaryTeal.withValues(alpha: 0.14),
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isSelected ? AppTheme.primaryTeal : AppTheme.inkSecondary,
              ),
              side: BorderSide(
                color: isSelected ? AppTheme.primaryTeal : AppTheme.borderSlate,
              ),
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }
}
