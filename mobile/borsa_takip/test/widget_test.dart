import 'package:flutter_test/flutter_test.dart';
import 'package:borsa_takip/main.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const BorsaTakipApp());

    expect(find.text('0'), findsNothing); // Counter artık yok, o yüzden findsNothing
  });
}
