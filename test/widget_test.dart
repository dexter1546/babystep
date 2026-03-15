import 'package:flutter_test/flutter_test.dart';
import 'package:babystep/main.dart';

void main() {
  testWidgets('BabyStep app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const BabyStepApp());
    await tester.pump();
  });
}
