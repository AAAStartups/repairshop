import 'package:flutter_test/flutter_test.dart';
import 'package:quickfix/features/orders/presentation/screens/repair_documents.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Generate itemized invoice and per-service certificate PDFs offline',
      () async {
    const data = {
      'invoiceNumber': 'FX-TEST',
      'serial': 'FXW-TEST',
      'bookingNumber': 'TEST',
      'issuedAt': '2026-12-01T00:00:00Z',
      'total': 250.50,
      'method': 'CASH',
      'items': [
        {
          'title': 'Screen',
          'price': 250.50,
          'durationDays': 90,
          'expiresAt': '2027-03-01T00:00:00Z'
        }
      ]
    };
    for (final invoice in [true, false]) {
      final bytes = await buildDocument(data, invoice: invoice);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(1000));
    }
  });
}
