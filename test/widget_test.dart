import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/main.dart';

void main() {
  testWidgets('Nexus shows Firebase setup without demo people', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: NexusApp()));
    await tester.pumpAndSettle();

    expect(find.text('Connect Nexus to Firebase'), findsOneWidget);
    expect(find.text('Public directory'), findsNothing);
  });
}
