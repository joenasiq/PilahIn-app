import 'package:pilahin_app/features/scan/data/mock_waste_classifier.dart';
import 'package:pilahin_app/features/scan/presentation/classification_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pilahin_app/app.dart';

import 'package:pilahin_app/features/auth/presentation/auth_controller.dart';
import 'package:pilahin_app/features/scan/presentation/scan_controller.dart';
import 'package:pilahin_app/features/gamification/presentation/gamification_provider.dart';
import 'package:pilahin_app/features/history/presentation/history_provider.dart';
import 'package:pilahin_app/features/scan/data/scan_camera_service.dart';
import 'package:pilahin_app/features/gamification/data/mock_gamification_repository.dart';
import 'package:pilahin_app/features/home/data/mock_home_repository.dart';
import 'package:pilahin_app/features/home/presentation/home_provider.dart';
import 'package:pilahin_app/features/voucher/presentation/voucher_provider.dart';

import '../../features/history/helpers/fake_history_repository.dart';
import '../../features/auth/helpers/fake_auth_repository.dart';
import 'fake_webview_platform.dart';

class FakeScanService implements ScanCameraService {
  bool get isInitialized => true;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<String?> takePicture() async => 'fake_image.jpg';

  Future<void> toggleFlash() async {}

  @override
  Future<void> setFlash(bool isFlashOn) async {}

  @override
  Widget getPreviewWidget() => const SizedBox();

  @override
  double? get previewAspectRatio => null;
}

Future<void> pumpApp(WidgetTester tester) async {
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  SharedPreferences.setMockInitialValues({});
  installFakeWebViewPlatform();
  final prefs = await SharedPreferences.getInstance();
  final fakeHistoryRepo = FakeHistoryRepository();
  final fakeGamificationRepo = MockGamificationRepository();
  final fakeAuthRepo = FakeAuthRepository(prefs);

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        scanCameraServiceProvider.overrideWithValue(FakeScanService()),
        historyRepositoryProvider.overrideWithValue(fakeHistoryRepo),
        voucherRepositoryProvider.overrideWith((ref) => null),
        gamificationRepositoryProvider.overrideWithValue(fakeGamificationRepo),
        homeRepositoryProvider.overrideWithValue(
          MockHomeRepository(fakeGamificationRepo),
        ),
        wasteClassifierProvider.overrideWithValue(MockWasteClassifier()),
        progressionServiceProvider.overrideWith((ref) => null),
        authRepositoryProvider.overrideWithValue(fakeAuthRepo),
      ],
      child: const App(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 3));
}
