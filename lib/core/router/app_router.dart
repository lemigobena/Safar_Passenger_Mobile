import 'package:flutter/material.dart';

import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/services/auth_service.dart';
import '../../features/reservations/models/reservation_model.dart';
import '../../features/reservations/screens/my_tickets_screen.dart';
import '../../features/reservations/services/reservation_service.dart';
import '../../features/trips/screens/search_trips_screen.dart';
import '../../features/trips/services/trip_service.dart';
import '../../features/trips/widgets/ussd_fallback_sheet.dart';
import '../../shared/models/user_model.dart';
import '../../shared/widgets/loading_indicator.dart';
import '../../shared/widgets/safar_bottom_nav.dart';
import '../../shared/widgets/safar_top_bar.dart';
import '../l10n/app_strings.dart';
import '../l10n/locale_controller.dart';
import '../network/api_client.dart';
import '../storage/local_cache.dart';

/// Root auth gate & 3-tab navigation shell for Safar Passenger Mobile.
///
/// - No saved JWT → opens `01 Login` immediately.
/// - Saved JWT → validates via `GET /api/auth/me` (falls back to cached user offline).
/// - `401 Unauthorized` → clears session and returns to `01 Login`.
class AppRouter extends StatefulWidget {
  final LocalCache? cache;
  final LocaleController localeController;
  final AuthService? authService;
  final TripService? tripService;
  final ReservationService? reservationService;
  final bool initialSkipAuthCheck;

  const AppRouter({
    super.key,
    required this.localeController,
    this.cache,
    this.authService,
    this.tripService,
    this.reservationService,
    this.initialSkipAuthCheck = false,
  });

  @override
  State<AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<AppRouter> {
  bool _checkingSession = false;
  UserModel? _currentUser;
  int _tab = 0;

  final List<ReservationModel> _demoTickets = [
    const ReservationModel(
      bookingCode: 'SFR-4912',
      route: 'Addis Ababa → Hawassa',
      origin: 'Addis Ababa',
      destination: 'Hawassa',
      departureTime: '09:00',
      plateNo: 'ET-2-91034',
      seatNo: 4,
      amountEtb: 650,
      status: 'Confirmed',
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (!widget.initialSkipAuthCheck) {
      _restoreSession();
    }
  }

  Future<void> _restoreSession() async {
    final token = widget.cache?.getToken();
    final service = widget.authService;
    if (token == null || token.isEmpty || service == null) return;

    setState(() => _checkingSession = true);
    try {
      final user = await service.fetchMe();
      if (!mounted) return;
      await widget.localeController.setLocale(
        AppLocale.fromCode(user.preferredLang),
      );
      setState(() {
        _currentUser = user;
        _checkingSession = false;
      });
    } on UnauthorizedException {
      await service.logout();
      if (!mounted) return;
      setState(() {
        _currentUser = null;
        _checkingSession = false;
      });
    } on OfflineException {
      final cachedJson = widget.cache?.getUserJson();
      if (!mounted) return;
      setState(() {
        _currentUser =
            cachedJson != null ? UserModel.fromJson(cachedJson) : null;
        _checkingSession = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingSession = false);
    }
  }

  void _onAuthenticated(AuthSession session) {
    widget.localeController.setLocale(
      AppLocale.fromCode(session.user.preferredLang),
    );
    setState(() {
      _currentUser = session.user;
      _tab = 0;
    });
  }

  Future<void> _logout() async {
    await widget.authService?.logout();
    if (!mounted) return;
    setState(() {
      _currentUser = null;
      _tab = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final s = widget.localeController.strings;
        final locale = widget.localeController.locale;

        if (_checkingSession) {
          return Scaffold(
            body: LoadingIndicator(message: s.loading),
          );
        }

        if (_currentUser == null) {
          return LoginScreen(
            authService: widget.authService,
            localeController: widget.localeController,
            onAuthenticated: _onAuthenticated,
            onDialUssd: () => showUssdFallbackSheet(
              context: context,
              strings: s,
              tripService: widget.tripService,
            ),
          );
        }

        final pages = [
          SearchTripsScreen(
            tripService: widget.tripService,
            localeController: widget.localeController,
            defaultPhone: _currentUser?.phone,
            onBooked: (route, seatNo, amountEtb) {
              setState(() {
                _demoTickets.insert(
                  0,
                  ReservationModel(
                    bookingCode: 'SFR-2026-${1000 + _demoTickets.length}',
                    route: route,
                    departureTime: 'Today',
                    seatNo: seatNo,
                    amountEtb: amountEtb,
                    status: 'Confirmed',
                  ),
                );
                _tab = 1;
              });
            },
          ),
          MyTicketsScreen(tickets: _demoTickets),
          _ProfilePlaceholderTab(
            user: _currentUser!,
            strings: s,
            onLogout: _logout,
          ),
        ];

        return Scaffold(
          appBar: SafarTopBar(
            activeLocale: locale,
            onLocaleChanged: widget.localeController.setLocale,
          ),
          body: IndexedStack(index: _tab, children: pages),
          bottomNavigationBar: SafarBottomNav(
            currentIndex: _tab,
            strings: s,
            onTap: (i) => setState(() => _tab = i),
          ),
        );
      },
    );
  }
}

class _ProfilePlaceholderTab extends StatelessWidget {
  final UserModel user;
  final AppStrings strings;
  final VoidCallback onLogout;

  const _ProfilePlaceholderTab({
    required this.user,
    required this.strings,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(user.phone),
            trailing: TextButton(
              onPressed: onLogout,
              child: Text(strings.logout),
            ),
          ),
        ),
      ],
    );
  }
}
