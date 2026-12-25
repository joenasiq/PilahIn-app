import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pilahin_app/core/constants/app_constants.dart';
import 'package:pilahin_app/core/guest/guest_progress_store.dart';
import 'package:pilahin_app/features/auth/domain/app_user.dart';
import 'package:pilahin_app/features/auth/presentation/auth_controller.dart';
import 'package:pilahin_app/features/gamification/data/daily_login_reward_service.dart';
import 'package:pilahin_app/features/gamification/data/guest_gamification_repository.dart';
import 'package:pilahin_app/features/gamification/domain/reference_data.dart';
import 'package:pilahin_app/features/gamification/presentation/gamification_provider.dart';
import 'package:pilahin_app/features/home/data/home_repository.dart';
import 'package:pilahin_app/features/home/domain/home_summary.dart';
import 'package:pilahin_app/features/home/presentation/home_provider.dart';
import 'package:pilahin_app/features/home/presentation/widgets/level_card.dart';
import 'package:pilahin_app/features/history/presentation/history_provider.dart';
import 'package:pilahin_app/features/scan/data/gallery_picker_service.dart';
import 'package:pilahin_app/features/scan/data/scan_camera_service.dart';
import 'package:pilahin_app/features/scan/presentation/scan_controller.dart';

import '../../history/helpers/fake_history_repository.dart';

class _StubAuthController extends AuthController {
  _StubAuthController(this._user);
  final AppUser? _user;

  @override
  Future<AppUser?> build() async => _user;
}

class _StubHomeRepository implements HomeRepository {
  @override
  Future<HomeSummary> getHomeSummary({
    required String userName,
    required bool isDemoOrGuest,
  }) async {
    return HomeSummary(
      userName: userName,
      levelName: 'Pemilah Pemula',
      level: 1,
      points: 0,
      pointsToNextLevel: 300,
      streakDays: 2,
      unlockedBadges: 0,
      totalBadges: kBadges.length,
      dailyMissions: const [],
    );
  }
}

class _NoopCamera implements ScanCameraService {
  @override
  Future<void> initialize() async {}
  @override
  Future<void> dispose() async {}
  @override
  Future<String?> takePicture() async => 'a.jpg';
  @override
  Future<void> setFlash(bool isFlashOn) async {}
  @override
  Widget getPreviewWidget() => const SizedBox();
  @override
  double? get previewAspectRatio => null;
}

class _NoopGallery implements GalleryPickerService {
  @override
  Future<String?> pickImage() async => null;
}

void main() {
  group('LevelCard max level', () {
    testWidgets('menampilkan teks Level Maksimal tanpa Level 51', (
      tester,
    ) async {
      final summary = HomeSummary(
        userName: 'Juan',
        levelName: 'Legenda Ekosistem',
        level: 50,
        points: 11075,
        pointsToNextLevel: 0,
        streakDays: 60,
        unlockedBadges: 5,
        totalBadges: kBadges.length,
        dailyMissions: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LevelCard(summary: summary)),
        ),
      );

      expect(find.text('Level 50: Legenda Ekosistem'), findsOneWidget);
      expect(find.text('Level Maksimal Tercapai'), findsOneWidget);
      expect(find.text('Level Maksimal'), findsOneWidget);
      expect(find.textContaining('Level 51'), findsNothing);
    });
  });

  group('Sinkronisasi level, demo user, dan badge login_streak_7', () {
    test('homeSummaryProvider menyinkronkan level & sisa poin dari totalPoints', () async {
      const uid = 'firebase_uid_xyz';
      SharedPreferences.setMockInitialValues({
        '${AppConstants.keyMissionPointsPrefix}_$uid': 350,
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          historyRepositoryProvider.overrideWithValue(FakeHistoryRepository()),
          homeRepositoryProvider.overrideWithValue(_StubHomeRepository()),
          authControllerProvider.overrideWith(
            () => _StubAuthController(
              const AppUser(
                id: uid,
                email: 'user@example.com',
                displayName: 'User Biasa',
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Pastikan auth sudah selesai memuat & keepAlive autoDispose selama baca.
      await container.read(authControllerProvider.future);
      final sub = container.listen(homeSummaryProvider, (_, _) {});
      addTearDown(sub.close);
      final summary = await container.read(homeSummaryProvider.future);

      expect(summary.points, 350);
      expect(summary.level, 2);
      expect(summary.levelName, 'Juru Kompos');
      expect(summary.pointsToNextLevel, 350); // 700 - 350
    });

    test('isDemoOrGuestProvider mengenali akun demo Firebase berdasar email', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authControllerProvider.overrideWith(
            () => _StubAuthController(
              const AppUser(
                id: 'randomFirebaseUid123456',
                email: AppConstants.demoEmail,
                displayName: AppConstants.demoDisplayName,
                isGuest: false,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authControllerProvider.future);
      expect(container.read(isDemoOrGuestProvider), isTrue);
    });

    test('badgesProvider memuat login_streak_7 dengan progres & status klaim', () async {
      const uid = 'guest_id';
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final rewardService = DailyLoginRewardService(prefs);
      for (var day = 1; day <= 3; day++) {
        await rewardService.claimIfEligible(uid, now: DateTime(2026, 11, day));
      }

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          currentUserIdProvider.overrideWithValue(uid),
          gamificationRepositoryProvider.overrideWithValue(
            GuestGamificationRepository(GuestProgressStore(prefs)),
          ),
        ],
      );
      addTearDown(container.dispose);

      var badges = await container.read(badgesProvider.future);
      var loginBadge = badges.firstWhere(
        (b) => b.id == AppConstants.loginStreakBadgeId,
      );
      expect(loginBadge.progres, 3);
      expect(loginBadge.isOpen, isFalse);

      // Lanjutkan hingga hari ke-7 -> badge terbuka.
      for (var day = 4; day <= 7; day++) {
        await rewardService.claimIfEligible(uid, now: DateTime(2026, 11, day));
      }
      container.invalidate(badgesProvider);
      badges = await container.read(badgesProvider.future);
      loginBadge = badges.firstWhere(
        (b) => b.id == AppConstants.loginStreakBadgeId,
      );
      expect(loginBadge.progres, 7);
      expect(loginBadge.isOpen, isTrue);
    });
  });

  group('ScanController rebuild safety', () {
    test('tidak melempar LateInitializationError saat provider di-invalidate', () {
      final container = ProviderContainer(
        overrides: [
          scanCameraServiceProvider.overrideWithValue(_NoopCamera()),
          galleryPickerServiceProvider.overrideWithValue(_NoopGallery()),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(scanControllerProvider).status, ScanStatus.initial);
      container.invalidate(scanControllerProvider);
      expect(container.read(scanControllerProvider).status, ScanStatus.initial);
    });
  });
}
