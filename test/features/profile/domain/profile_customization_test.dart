import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pilahin_app/core/waste/waste_types.dart';
import 'package:pilahin_app/features/auth/domain/app_user.dart';
import 'package:pilahin_app/features/auth/presentation/auth_controller.dart';
import 'package:pilahin_app/features/gamification/domain/badge.dart';
import 'package:pilahin_app/features/gamification/domain/gamification_repository.dart';
import 'package:pilahin_app/features/gamification/domain/mission.dart';
import 'package:pilahin_app/features/gamification/presentation/gamification_provider.dart';
import 'package:pilahin_app/features/history/domain/history_entry.dart';
import 'package:pilahin_app/features/history/presentation/history_provider.dart';
import 'package:pilahin_app/features/home/data/home_repository.dart';
import 'package:pilahin_app/features/home/domain/home_summary.dart';
import 'package:pilahin_app/features/home/presentation/home_provider.dart';
import 'package:pilahin_app/features/profile/data/guest_profile_customization_repository.dart';
import 'package:pilahin_app/features/profile/domain/profile_customization.dart';
import 'package:pilahin_app/features/profile/presentation/profile_customization_provider.dart';

import '../../history/helpers/fake_history_repository.dart';

AppBadge _makeBadge(String id, String name, {required bool unlocked}) {
  return AppBadge(
    id: id,
    nama: name,
    deskripsi: 'Syarat $name',
    kategori: 'umum',
    iconKey: 'star',
    progres: unlocked ? 1 : 0,
    target: 1,
    satuan: 'pemindaian',
    tanggalDiraih: unlocked ? DateTime(2026, 11, 20) : null,
    hadiahPoin: 20,
  );
}

class _StubAuth extends AuthController {
  _StubAuth(this._user);
  final AppUser? _user;
  @override
  Future<AppUser?> build() async => _user;
}

class _StubHomeRepo implements HomeRepository {
  _StubHomeRepo({this.streak = 0, this.bestStreak = 0});
  final int streak;
  final int bestStreak;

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
      streakDays: streak,
      bestStreakDays: bestStreak,
      unlockedBadges: 0,
      totalBadges: 16,
      dailyMissions: const [],
    );
  }
}

class _StubGamificationRepo implements GamificationRepository {
  _StubGamificationRepo(this._badges);
  final List<AppBadge> _badges;

  @override
  Future<List<AppBadge>> getBadges() async => _badges;

  @override
  Future<List<Mission>> getMissions() async => const [];
}

void main() {
  group('evaluateCustomizationUnlocks — Border Pemula (0/3 .. 3/3)', () {
    test('progres 0/3 saat tamu tanpa scan dan tanpa daily quest', () {
      final result = evaluateCustomizationUnlocks(
        stored: ProfileCustomizationState.empty,
        isLoggedIn: false,
        totalScans: 0,
        completedDailyQuestNow: false,
        currentLevel: 1,
        bestStreakDays: 0,
        badges: const [],
      );

      expect(result.borderProgress.completedCount, 0);
      expect(result.borderProgress.isComplete, isFalse);
      expect(
        result.updatedState.isBorderUnlocked(kBeginnerBorderId),
        isFalse,
      );
      expect(result.newUnlocks, isEmpty);
    });

    test('progres 2/3 saat login + scan pertama tetapi belum daily quest', () {
      final result = evaluateCustomizationUnlocks(
        stored: ProfileCustomizationState.empty,
        isLoggedIn: true,
        totalScans: 1,
        completedDailyQuestNow: false,
        currentLevel: 1,
        bestStreakDays: 1,
        badges: const [],
      );

      expect(result.borderProgress.hasLoggedIn, isTrue);
      expect(result.borderProgress.hasFirstScan, isTrue);
      expect(result.borderProgress.hasCompletedDailyQuest, isFalse);
      expect(result.borderProgress.completedCount, 2);
      expect(
        result.updatedState.isBorderUnlocked(kBeginnerBorderId),
        isFalse,
      );
    });

    test('auto-unlock pada 3/3 dan toast hanya muncul sekali', () {
      final first = evaluateCustomizationUnlocks(
        stored: ProfileCustomizationState.empty,
        isLoggedIn: true,
        totalScans: 1,
        completedDailyQuestNow: true,
        currentLevel: 1,
        bestStreakDays: 1,
        badges: const [],
      );

      expect(first.borderProgress.completedCount, 3);
      expect(first.borderProgress.isComplete, isTrue);
      expect(first.updatedState.isBorderUnlocked(kBeginnerBorderId), isTrue);
      expect(first.newUnlocks, hasLength(1));
      expect(first.newUnlocks.first.category, CosmeticCategory.border);
      expect(first.newUnlocks.first.itemId, kBeginnerBorderId);

      // Evaluasi ulang dengan state terbaru tidak boleh memicu toast ganda.
      final second = evaluateCustomizationUnlocks(
        stored: first.updatedState,
        isLoggedIn: true,
        totalScans: 2,
        completedDailyQuestNow: true,
        currentLevel: 1,
        bestStreakDays: 1,
        badges: const [],
      );
      expect(second.updatedState.isBorderUnlocked(kBeginnerBorderId), isTrue);
      expect(second.newUnlocks, isEmpty);
    });
  });

  group('evaluateCustomizationUnlocks — Banner Eksklusif (Lv 50 OR Streak 60)', () {
    test('tetap terkunci di Level 49 dan Streak 59 hari', () {
      final result = evaluateCustomizationUnlocks(
        stored: ProfileCustomizationState.empty,
        isLoggedIn: true,
        totalScans: 100,
        completedDailyQuestNow: true,
        currentLevel: 49,
        bestStreakDays: 59,
        badges: const [],
      );

      expect(result.bannerProgress.isComplete, isFalse);
      expect(result.bannerProgress.levelRatio, closeTo(49 / 50, 0.001));
      expect(result.bannerProgress.streakRatio, closeTo(59 / 60, 0.001));
      expect(
        result.updatedState.isBannerUnlocked(kExclusiveBannerId),
        isFalse,
      );
    });

    test('terbuka otomatis saat mencapai Level 50 meski streak < 60', () {
      final result = evaluateCustomizationUnlocks(
        stored: ProfileCustomizationState.empty,
        isLoggedIn: true,
        totalScans: 500,
        completedDailyQuestNow: false,
        currentLevel: 50,
        bestStreakDays: 12,
        badges: const [],
      );

      expect(result.bannerProgress.isLevelMet, isTrue);
      expect(result.bannerProgress.isStreakMet, isFalse);
      expect(
        result.updatedState.isBannerUnlocked(kExclusiveBannerId),
        isTrue,
      );
      expect(
        result.newUnlocks.any(
          (e) =>
              e.category == CosmeticCategory.banner &&
              e.itemId == kExclusiveBannerId,
        ),
        isTrue,
      );
    });

    test('terbuka otomatis saat mencapai Streak 60 hari meski Level < 50', () {
      final result = evaluateCustomizationUnlocks(
        stored: ProfileCustomizationState.empty,
        isLoggedIn: true,
        totalScans: 60,
        completedDailyQuestNow: false,
        currentLevel: 5,
        bestStreakDays: 60,
        badges: const [],
      );

      expect(result.bannerProgress.isLevelMet, isFalse);
      expect(result.bannerProgress.isStreakMet, isTrue);
      expect(
        result.updatedState.isBannerUnlocked(kExclusiveBannerId),
        isTrue,
      );
    });
  });

  group('evaluateCustomizationUnlocks — Title dari Badge', () {
    test('badge terbuka langsung menjadi title terbuka di urutan atas & memicu toast', () {
      final initial = evaluateCustomizationUnlocks(
        stored: ProfileCustomizationState.empty,
        isLoggedIn: true,
        totalScans: 0,
        completedDailyQuestNow: false,
        currentLevel: 1,
        bestStreakDays: 0,
        badges: [
          _makeBadge('pahlawan_hijau', 'Pahlawan Hijau', unlocked: false),
          _makeBadge('pemilah_pemula', 'Pemilah Pemula', unlocked: false),
        ],
      );
      expect(initial.newUnlocks, isEmpty);

      // Badge kedua terbuka -> langsung muncul di atas & emit toast title.
      final afterScan = evaluateCustomizationUnlocks(
        stored: initial.updatedState,
        isLoggedIn: true,
        totalScans: 1,
        completedDailyQuestNow: false,
        currentLevel: 1,
        bestStreakDays: 1,
        badges: [
          _makeBadge('pahlawan_hijau', 'Pahlawan Hijau', unlocked: false),
          _makeBadge('pemilah_pemula', 'Pemilah Pemula', unlocked: true),
        ],
      );

      expect(afterScan.titles.first.id, 'pemilah_pemula');
      expect(afterScan.titles.first.isUnlocked, isTrue);
      expect(afterScan.newUnlocks, hasLength(1));
      expect(afterScan.newUnlocks.first.category, CosmeticCategory.title);
      expect(afterScan.newUnlocks.first.itemId, 'pemilah_pemula');
    });
  });

  group('Serialisasi & ProfileCustomizationNotifier (equip / unequip)', () {
    test('GuestProfileCustomizationRepository menyimpan & memuat state', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = GuestProfileCustomizationRepository(prefs);

      const original = ProfileCustomizationState(
        equippedBorderId: kBeginnerBorderId,
        equippedBannerId: kExclusiveBannerId,
        equippedTitleId: 'pemilah_pemula',
        unlockedBorderIds: {kBeginnerBorderId},
        unlockedBannerIds: {kExclusiveBannerId},
        hasCompletedDailyQuest: true,
        notifiedUnlockIds: {'border:$kBeginnerBorderId'},
        initializedNotifications: true,
      );

      await repo.save('u1', original);
      final loaded = await repo.load('u1');

      expect(loaded.equippedBorderId, kBeginnerBorderId);
      expect(loaded.equippedBannerId, kExclusiveBannerId);
      expect(loaded.equippedTitleId, 'pemilah_pemula');
      expect(loaded.unlockedBorderIds, contains(kBeginnerBorderId));
      expect(loaded.unlockedBannerIds, contains(kExclusiveBannerId));
      expect(loaded.hasCompletedDailyQuest, isTrue);
      expect(loaded.notifiedUnlockIds, contains('border:$kBeginnerBorderId'));
    });

    test('notifier menolak equip item terkunci dan mengizinkan equip/unequip item terbuka', () async {
      const uid = 'user_custom_1';
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final historyRepo = FakeHistoryRepository();
      // 1 scan biologis menyelesaikan daily_banana_1 (target 1) + syarat scan pertama!
      await historyRepo.add(
        HistoryEntry(
          scanKey: 'scan_1',
          userId: uid,
          wasteType: WasteType.biological,
          confidence: 0.92,
          isUncertain: false,
          pointsEarned: 10,
          createdAt: DateTime.now(),
        ),
      );

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          historyRepositoryProvider.overrideWithValue(historyRepo),
          homeRepositoryProvider.overrideWithValue(
            _StubHomeRepo(streak: 1, bestStreak: 1),
          ),
          gamificationRepositoryProvider.overrideWithValue(
            _StubGamificationRepo([
              _makeBadge('pemilah_pemula', 'Pemilah Pemula', unlocked: true),
              _makeBadge('master_kompos', 'Master Kompos', unlocked: false),
            ]),
          ),
          authControllerProvider.overrideWith(
            () => _StubAuth(
              const AppUser(
                id: uid,
                email: 'user@example.com',
                displayName: 'Juan',
                isGuest: false,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authControllerProvider.future);
      final sub = container.listen(profileCustomizationProvider, (_, _) {});
      addTearDown(sub.close);

      final snapshot = await container.read(
        profileCustomizationProvider.future,
      );
      final notifier = container.read(profileCustomizationProvider.notifier);

      // Border Pemula otomatis terbuka (login + scan + daily_banana_1 selesai).
      expect(snapshot.isBeginnerBorderUnlocked, isTrue);
      // Banner Eksklusif masih terkunci (Level 1, Streak 1).
      expect(snapshot.isExclusiveBannerUnlocked, isFalse);

      // Equip item terkunci ditolak.
      expect(await notifier.equipBanner(kExclusiveBannerId), isFalse);
      expect(await notifier.equipTitle('master_kompos'), isFalse);

      // Equip item terbuka berhasil.
      expect(await notifier.equipBorder(kBeginnerBorderId), isTrue);
      expect(await notifier.equipTitle('pemilah_pemula'), isTrue);

      var updated = container.read(profileCustomizationProvider).value!;
      expect(updated.activeBorderId, kBeginnerBorderId);
      expect(updated.equippedTitle?.id, 'pemilah_pemula');

      // Unequip (lepas) berhasil.
      expect(await notifier.equipBorder(null), isTrue);
      expect(await notifier.equipTitle(null), isTrue);
      updated = container.read(profileCustomizationProvider).value!;
      expect(updated.activeBorderId, isNull);
      expect(updated.equippedTitle, isNull);
    });
  });
}
