import 'package:flutter/material.dart';

import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/services/auth_service.dart';
import '../../features/payments/screens/payment_screen.dart';
import '../../features/payments/services/payment_service.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/reservations/models/reservation_model.dart';
import '../../features/reservations/screens/cancellation_refund_screen.dart';
import '../../features/reservations/screens/my_tickets_screen.dart';
import '../../features/reservations/screens/seat_selection_screen.dart';
import '../../features/reservations/services/reservation_service.dart';
import '../../features/trips/models/trip_model.dart';
import '../../features/trips/screens/search_trips_screen.dart';
import '../../features/trips/screens/trip_details_screen.dart';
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

/// Root auth gate & full end-to-end navigation shell for Safar Passenger Mobile.
///
/// Flow:
/// - No saved JWT → `01 Login` (`02 Register`, `10 Lockout`)
/// - Authenticated → 3-tab shell (`Search`, `Tickets`, `Profile`):
///   - `03 Search Trips` → `Trip Details` → `04 2+2 Seat Map` (`09` conflict/expiry)
///     → `05 Checkout` → `06 My Tickets & QR` (`08 Offline Pass`) → `11 Refund Stepper`
///   - `Profile` & Trip History (`FE-143`)
class AppRouter extends StatefulWidget {
  final LocalCache? cache;
  final LocaleController localeController;
  final AuthService? authService;
  final TripService? tripService;
  final ReservationService? reservationService;
  final PaymentService? paymentService;
  final UserModel? initialUser;
  final bool initialSkipAuthCheck;

  const AppRouter({
    super.key,
    required this.localeController,
    this.cache,
    this.authService,
    this.tripService,
    this.reservationService,
    this.paymentService,
    this.initialUser,
    this.initialSkipAuthCheck = false,
  });

  @override
  State<AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<AppRouter> {
  bool _checkingSession = false;
  UserModel? _currentUser;
  int _tab = 0;

  List<ReservationModel> _tickets = [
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
  List<RefundItem> _refunds = const [];

  @override
  void initState() {
    super.initState();
    _currentUser = widget.initialUser;
    if (!widget.initialSkipAuthCheck && _currentUser == null) {
      _restoreSession();
    } else if (_currentUser != null) {
      _refreshTicketsAndRefunds();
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
      await _refreshTicketsAndRefunds();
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
      if (_currentUser != null) {
        await _refreshTicketsAndRefunds();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingSession = false);
    }
  }

  Future<void> _refreshTicketsAndRefunds() async {
    final resService = widget.reservationService;
    final payService = widget.paymentService;

    try {
      if (resService != null && resService.apiClient != null) {
        final result = await resService.fetchMyTickets(status: 'all');
        if (mounted) {
          setState(() => _tickets = result.tickets);
        }
      }
    } catch (_) {
      // Retain current/cached list gracefully.
    }

    try {
      if (payService != null && payService.apiClient != null) {
        final refunds = await payService.fetchRefunds();
        if (mounted) {
          setState(() => _refunds = refunds);
        }
      }
    } catch (_) {
      // Ignore refund refresh errors when offline.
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
    _refreshTicketsAndRefunds();
  }

  Future<void> _logout() async {
    await widget.authService?.logout();
    if (!mounted) return;
    setState(() {
      _currentUser = null;
      _tab = 0;
    });
  }

  void _openUssdSheet(BuildContext context) {
    showUssdFallbackSheet(
      context: context,
      strings: widget.localeController.strings,
      tripService: widget.tripService,
      defaultPhone: _currentUser?.phone,
    );
  }

  void _openTripFlow(BuildContext context, TripModel trip) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (detailsCtx) => TripDetailsScreen(
          trip: trip,
          localeController: widget.localeController,
          tripService: widget.tripService,
          onSelectSeat: () {
            Navigator.of(detailsCtx).push(
              MaterialPageRoute<void>(
                builder: (seatCtx) => SeatSelectionScreen(
                  trip: trip,
                  reservationService: widget.reservationService,
                  localeController: widget.localeController,
                  onProceedToCheckout: (hold) {
                    Navigator.of(seatCtx).push(
                      MaterialPageRoute<void>(
                        builder: (payCtx) => PaymentScreen(
                          trip: trip,
                          hold: hold,
                          localeController: widget.localeController,
                          paymentService: widget.paymentService,
                          defaultPhone: _currentUser?.phone,
                          onHoldExpired: () {
                            Navigator.of(payCtx).pop();
                            Navigator.of(seatCtx).pushReplacement(
                              MaterialPageRoute<void>(
                                builder: (_) => SeatSelectionScreen(
                                  trip: trip,
                                  reservationService: widget.reservationService,
                                  localeController: widget.localeController,
                                  initialConflictSeatNo: hold.seatNo,
                                  initialExpired: true,
                                ),
                              ),
                            );
                          },
                          onPaid: (ticket) {
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                            setState(() {
                              _tickets = [ticket, ..._tickets];
                              _tab = 1;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  widget.localeController.strings
                                      .ticketBookedCode(ticket.bookingCode),
                                ),
                              ),
                            );
                            _refreshTicketsAndRefunds();
                          },
                        ),
                      ),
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

  RefundItem? _findRefundFor(ReservationModel ticket) {
    for (final r in _refunds) {
      if (r.bookingCode == ticket.bookingCode) return r;
    }
    return null;
  }

  void _openCancelAndRefund(BuildContext context, ReservationModel ticket) {
    final refund = _findRefundFor(ticket);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CancellationRefundScreen(
          ticket: ticket,
          refund: refund,
          localeController: widget.localeController,
        ),
      ),
    );
  }

  void _openHistoryTicket(BuildContext context, ReservationModel ticket) {
    if (ticket.isCancelled || _findRefundFor(ticket) != null) {
      _openCancelAndRefund(context, ticket);
      return;
    }
    setState(() => _tab = 1);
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

        final user = _currentUser;
        if (user == null) {
          return LoginScreen(
            authService: widget.authService,
            localeController: widget.localeController,
            onAuthenticated: _onAuthenticated,
            onDialUssd: () => _openUssdSheet(context),
          );
        }

        final pages = [
          SearchTripsScreen(
            tripService: widget.tripService,
            localeController: widget.localeController,
            defaultPhone: user.phone,
            onSelectTrip: (trip) => _openTripFlow(context, trip),
            onBooked: (route, seatNo, amountEtb) {
              setState(() {
                _tickets = [
                  ReservationModel(
                    bookingCode: 'SFR-2026-${1000 + _tickets.length}',
                    route: route,
                    departureTime: 'Today',
                    seatNo: seatNo,
                    amountEtb: amountEtb,
                    status: 'Confirmed',
                  ),
                  ..._tickets,
                ];
                _tab = 1;
              });
            },
          ),
          MyTicketsScreen(
            tickets: _tickets,
            reservationService: widget.reservationService,
            localeController: widget.localeController,
            onCancelTicket: (ticket) => _openCancelAndRefund(context, ticket),
            onDialUssd: () => _openUssdSheet(context),
          ),
          ProfileScreen(
            user: user,
            localeController: widget.localeController,
            historyTickets: _tickets,
            refunds: _refunds,
            authService: widget.authService,
            onUserUpdated: (updated) => setState(() => _currentUser = updated),
            onOpenTicket: (ticket) => _openHistoryTicket(context, ticket),
            onDialUssd: () => _openUssdSheet(context),
            onLogout: _logout,
            onRefresh: _refreshTicketsAndRefunds,
          ),
        ];

        return Scaffold(
          appBar: SafarTopBar(
            title: _tab == 2 ? s.profileTitle : null,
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
