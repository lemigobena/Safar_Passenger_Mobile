import 'package:flutter/material.dart';

import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_retry_view.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/safar_top_bar.dart';
import '../../trips/models/trip_model.dart';
import '../../trips/services/trip_service.dart';

/// Displays FIFO demand-match notifications sent after an operator approves
/// a trip matching the passenger's `TripRequest`.
class NotificationsScreen extends StatefulWidget {
  final TripService? tripService;
  final LocaleController localeController;

  const NotificationsScreen({
    super.key,
    required this.localeController,
    this.tripService,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<DemandNotificationModel> _items = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = widget.tripService;
    if (service == null || service.apiClient == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await service.fetchNotifications();
      if (!mounted) return;
      setState(() => _items = res);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatSentAt(DateTime? dt) {
    if (dt == null) return '';
    final l = dt.toLocal();
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final s = widget.localeController.strings;
        final locale = widget.localeController.locale;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: SafarTopBar(
            showBack: true,
            title: 'Notifications',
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
                    icon: Icons.notifications_none_rounded,
                    title: 'No alerts yet',
                    message:
                        'When a station operator approves a trip matching your demand request, you will be notified here in FIFO order.',
                    actionLabel: 'Refresh',
                    onAction: _load,
                  )
                else
                  ..._items.map(
                    (n) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${n.origin} → ${n.destination}',
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.inkPrimary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.tealSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '#${n.fifoPosition} in queue',
                                      style: AppTheme.tabular(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primaryTeal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                n.message,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: AppTheme.inkPrimary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${n.dateEat}${n.timeWindowLabel.isNotEmpty ? ' · ${n.timeWindowLabel}' : ''} · ${n.fareEtb} ETB${n.sentAt != null ? ' · ${_formatSentAt(n.sentAt)}' : ''}',
                                style: AppTheme.tabular(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.inkSecondary,
                                ),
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
