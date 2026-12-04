import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickfix_admin/main.dart';

void main() {
  testWidgets('QuickFixAdminApp renders AdminLoginScreen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: QuickFixAdminApp()));
    await tester.pumpAndSettle();
    expect(find.textContaining('kaptonlab', findRichText: true), findsWidgets);
    expect(find.text('Admin Sign In'), findsOneWidget);
  });
}
