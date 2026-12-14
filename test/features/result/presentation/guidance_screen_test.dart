import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilahin_app/core/constants/app_constants.dart';
import 'package:pilahin_app/core/waste/waste_types.dart';
import 'package:pilahin_app/features/result/data/guidance_content.dart';
import 'package:pilahin_app/features/result/data/guidance_media.dart';
import 'package:pilahin_app/features/result/presentation/guidance_screen.dart';
import 'package:pilahin_app/features/result/presentation/result_screen.dart';
import 'package:pilahin_app/features/result/presentation/widgets/guidance_video_card.dart';
import 'package:pilahin_app/features/scan/domain/classification_result.dart';
import 'package:pilahin_app/features/scan/presentation/classification_controller.dart';

class MockClassificationController extends AsyncNotifier<ClassificationResult?>
    implements ClassificationController {
  final ClassificationResult? initialResult;
  MockClassificationController([this.initialResult]);

  @override
  Future<ClassificationResult?> build() async => initialResult;

  @override
  Future<void> classify(String imagePath) async {}
}

void main() {
  setUp(() {
    AppConstants.showMediaPlaceholders = true;
  });

  Widget createGuidanceTestWidget({
    required ClassificationResult result,
    GuidanceMediaResolver? resolver,
  }) {
    return ProviderScope(
      overrides: [
        if (resolver != null)
          guidanceMediaResolverProvider.overrideWithValue(resolver),
      ],
      child: MaterialApp(
        home: GuidanceScreen(result: result),
      ),
    );
  }

  group('GuidanceScreen Widget Tests', () {
    testWidgets('Panduan Kardus menampilkan kartu video, tempat sampah, dan tips pengolahan', (tester) async {
      final cardboardResult = ClassificationResult(
        wasteType: WasteType.cardboard,
        confidence: 0.95,
        imagePath: 'dummy.jpg',
        isUncertain: false,
        timestamp: DateTime.now(),
      );

      final fakeResolver = FakeGuidanceMediaResolver();

      await tester.pumpWidget(
        createGuidanceTestWidget(
          result: cardboardResult,
          resolver: fakeResolver,
        ),
      );
      await tester.pumpAndSettle();

      // Judul dan kartu tempat sampah
      expect(find.text('Kardus'), findsWidgets);
      expect(find.text('Buang ke: tempat sampah kuning'), findsOneWidget);

      // Bagian Contoh Cara Pengolahan dan kartu video YouTube kardus
      expect(find.text('Contoh Cara Pengolahan'), findsOneWidget);
      expect(find.byType(GuidanceVideoCard), findsOneWidget);
      expect(
        find.text('DIY Membuat Kotak Penyimpanan & Tempat Pensil dari Kardus'),
        findsOneWidget,
      );

      // Kartu Boleh dilakukan & Hindari
      expect(find.text('Boleh dilakukan'), findsOneWidget);
      expect(find.text('Hindari'), findsOneWidget);

      // Ide pemanfaatan kembali
      expect(find.text('Ide Pemanfaatan Kembali'), findsOneWidget);
    });

    testWidgets('Kartu video menampilkan fallback YouTube aman saat WebView tidak tersedia', (tester) async {
      final cardboardResult = ClassificationResult(
        wasteType: WasteType.cardboard,
        confidence: 0.95,
        imagePath: 'dummy.jpg',
        isUncertain: false,
        timestamp: DateTime.now(),
      );

      await tester.pumpWidget(
        createGuidanceTestWidget(result: cardboardResult),
      );
      await tester.pumpAndSettle();

      // Di lingkungan widget test tanpa WebViewPlatform, fallback aman tampil.
      expect(find.byType(GuidanceVideoCard), findsOneWidget);
      expect(
        find.text('Video tidak dapat diputar langsung di aplikasi'),
        findsOneWidget,
      );
      expect(find.text('Tonton di YouTube'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
    });

    testWidgets('Kartu video menampilkan tombol pintas YouTube untuk setiap jenis sampah', (tester) async {
      final biologicalResult = ClassificationResult(
        wasteType: WasteType.biological,
        confidence: 0.92,
        imagePath: 'dummy.jpg',
        isUncertain: false,
        timestamp: DateTime.now(),
      );

      await tester.pumpWidget(
        createGuidanceTestWidget(result: biologicalResult),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GuidanceVideoCard), findsOneWidget);
      expect(
        find.text('DIY Cara Membuat Kompos Sampah Dapur Tanpa Bau'),
        findsOneWidget,
      );
      expect(find.text('YouTube'), findsOneWidget);
    });

    testWidgets('Banner peringatan B3 hanya muncul untuk baterai dan tidak muncul untuk jenis lain', (tester) async {
      final batteryResult = ClassificationResult(
        wasteType: WasteType.battery,
        confidence: 0.90,
        imagePath: 'dummy.jpg',
        isUncertain: false,
        timestamp: DateTime.now(),
      );

      final biologicalResult = ClassificationResult(
        wasteType: WasteType.biological,
        confidence: 0.90,
        imagePath: 'dummy.jpg',
        isUncertain: false,
        timestamp: DateTime.now(),
      );

      // 1. Tes Baterai -> Banner B3 muncul
      await tester.pumpWidget(createGuidanceTestWidget(result: batteryResult));
      await tester.pumpAndSettle();

      expect(find.text('Perhatian: Limbah Berbahaya (B3)'), findsOneWidget);
      expect(find.text('Buang ke: tempat khusus limbah B3'), findsOneWidget);

      // 2. Tes Biologis -> Banner B3 TIDAK muncul
      await tester.pumpWidget(createGuidanceTestWidget(result: biologicalResult));
      await tester.pumpAndSettle();

      expect(find.text('Perhatian: Limbah Berbahaya (B3)'), findsNothing);
      expect(find.text('Buang ke: tempat sampah hijau'), findsOneWidget);
    });
  });

  group('ResultScreen 3 Ringkasan Widget Tests', () {
    testWidgets('Layar Hasil menampilkan 3 ringkasan sesuai jenis yang terdeteksi', (tester) async {
      final batteryResult = ClassificationResult(
        wasteType: WasteType.battery,
        confidence: 0.89,
        imagePath: 'dummy.jpg',
        isUncertain: false,
        timestamp: DateTime.now(),
      );

      final batteryGuidance = GuidanceContent.getGuidance(WasteType.battery);

      final controller = MockClassificationController(batteryResult);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            classificationControllerProvider.overrideWith(() => controller),
          ],
          child: const MaterialApp(
            home: ResultScreen(imagePath: 'dummy.jpg'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Memeriksa ketiga poin ringkasan baterai tampil di layar hasil
      expect(batteryGuidance.summaryPoints.length, 3);
      for (final point in batteryGuidance.summaryPoints) {
        expect(find.text(point), findsOneWidget);
      }
    });
  });
}
