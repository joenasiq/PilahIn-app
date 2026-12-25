import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/app_flow_test_support.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('Alur 4: Back sistem dari Pindai kembali ke Beranda', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    // Login as guest
    await tester.tap(find.text('Masuk Sebagai Tamu'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Go to Pindai
    await tester.tap(find.byIcon(Icons.crop_free).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Arahkan Kamera ke Sampah'), findsOneWidget);

    // Trigger system back pop
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Should be on Beranda
    expect(find.text('Beranda'), findsWidgets);
  });
}
