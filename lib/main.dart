import 'package:flutter/material.dart';

import 'core/l10n/locale_controller.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/storage/local_cache.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/services/auth_service.dart';
import 'features/payments/services/payment_service.dart';
import 'features/reservations/services/reservation_service.dart';
import 'features/trips/services/trip_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cache = await LocalCache.create();
  final localeController = LocaleController.fromCache(cache);
  final apiClient = ApiClient(tokenProvider: cache.getToken);

  runApp(
    SafarPassengerApp(
      cache: cache,
      localeController: localeController,
      authService: AuthService(apiClient: apiClient, cache: cache),
      tripService: TripService(apiClient: apiClient, cache: cache),
      reservationService: ReservationService(apiClient: apiClient, cache: cache),
      paymentService: PaymentService(apiClient: apiClient),
      showSplash: true,
    ),
  );
}

class SafarPassengerApp extends StatelessWidget {
  final LocalCache? cache;
  final LocaleController? localeController;
  final AuthService? authService;
  final TripService? tripService;
  final ReservationService? reservationService;
  final PaymentService? paymentService;
  final bool showSplash;

  const SafarPassengerApp({
    super.key,
    this.cache,
    this.localeController,
    this.authService,
    this.tripService,
    this.reservationService,
    this.paymentService,
    this.showSplash = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveLocale = localeController ?? LocaleController();

    return MaterialApp(
      title: 'SAFAR Passenger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: AppRouter(
        cache: cache,
        localeController: effectiveLocale,
        authService: authService,
        tripService: tripService,
        reservationService: reservationService,
        paymentService: paymentService,
        showSplash: showSplash,
      ),
    );
  }
}
