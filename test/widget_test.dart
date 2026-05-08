import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_weijhah_app/presentation_layer/app.dart';

void main() {
  testWidgets('App builds', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.byType(MyApp), findsOneWidget);
  });
}
