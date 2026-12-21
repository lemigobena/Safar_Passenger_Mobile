import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_passenger_mobile/core/l10n/locale_controller.dart';
import 'package:safar_passenger_mobile/core/router/app_router.dart';
import 'package:safar_passenger_mobile/core/theme/app_theme.dart';
import 'package:safar_passenger_mobile/shared/widgets/splash_screen.dart';

void main() {
  testWidgets('Splash screen plays and transitions smoothly to LoginScreen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final locale = LocaleController();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AppRouter(
          localeController: locale,
          showSplash: true,
          splashDuration: const Duration(milliseconds: 200),
        ),
      ),
    );

    expect(find.byType(SafarSplashScreen), findsOneWidget);
    expect(find.text('SAFAR'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.byType(SafarSplashScreen), findsNothing);
    expect(find.text('Welcome back!'), findsOneWidget);
  });

  testWidgets('Sign up transitions smoothly from LoginScreen to RegisterScreen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final locale = LocaleController();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AppRouter(
          localeController: locale,
          showSplash: false,
        ),
      ),
    );

    expect(find.text('Welcome back!'), findsOneWidget);
    await tester.tap(find.text('Sign up'));
    await tester.pump(const Duration(milliseconds: 120));
    // Mid-transition both screens fade/slide cleanly.
    await tester.pumpAndSettle();
    expect(find.text('Hey, welcome!'), findsOneWidget);

    final signInLink = find.text('Sign in').last;
    await tester.ensureVisible(signInLink);
    await tester.pumpAndSettle();
    await tester.tap(signInLink);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back!'), findsOneWidget);
  });
}
