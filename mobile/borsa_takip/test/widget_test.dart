import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:borsa_takip/services/api_key_manager.dart';
import 'package:borsa_takip/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await ApiKeyManager.init();

    await tester.pumpWidget(const BorsaTakipApp());
    expect(find.byType(BorsaTakipApp), findsOneWidget);
  });
}
