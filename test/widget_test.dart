import 'package:flutter_test/flutter_test.dart';
import 'package:imamku_app/main.dart';

void main() {
  testWidgets('App smoke test — renders splash screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ImamKuApp());
    expect(find.text('ImamKu'), findsOneWidget);
  });
}
