import 'package:flutter_test/flutter_test.dart';
import 'package:kurokaze/main.dart';

void main() {
  testWidgets('Kurokaze app renders HUD and controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const KurokazeApp());

    expect(find.text('KUROKAZE'), findsOneWidget);
    expect(find.text('PUNCH'), findsOneWidget);
    expect(find.text('KICK'), findsOneWidget);
    expect(find.text('STANCE'), findsOneWidget);
  });
}
