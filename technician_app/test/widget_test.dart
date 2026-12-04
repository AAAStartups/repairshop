import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickfix_technician/main.dart';

void main() {
  testWidgets('QuickFixTechApp renders StaffLoginScreen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: QuickFixTechApp()));
    await tester.pumpAndSettle();
    expect(find.textContaining('kaptonlab', findRichText: true), findsWidgets);
    expect(find.text('Authorized Staff Sign In'), findsOneWidget);
  });
}
