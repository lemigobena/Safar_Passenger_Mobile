import 'package:flutter_test/flutter_test.dart';
import 'package:safar_passenger_mobile/main.dart';

void main() {
  testWidgets('Passenger app opens on Login screen when unauthenticated',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SafarPassengerApp());
    expect(find.text('Welcome back!'), findsOneWidget);
    expect(find.text('SAFAR'), findsOneWidget);
  });
}
