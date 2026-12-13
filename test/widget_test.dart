import 'package:flutter_test/flutter_test.dart';
import 'package:safar_passenger_mobile/main.dart';

void main() {
  testWidgets('Passenger app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SafarPassengerApp());
    expect(find.text('SAFAR Passenger'), findsOneWidget);
  });
}
