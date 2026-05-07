import 'package:circa/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Circa app renders the explore screen', (tester) async {
    await tester.pumpWidget(const CircaApp());
    await tester.pump();

    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Open Mic Night'), findsOneWidget);
  });
}
