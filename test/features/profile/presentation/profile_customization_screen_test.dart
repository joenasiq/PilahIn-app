import 'package:flutter/material.dart';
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
import 'package:pilahin_app/features/profile/domain/profile_customization.dart';
import 'package:pilahin_app/features/profile/presentation/profile_customization_screen.dart';
import 'package:pilahin_app/features/profile/presentation/profile_screen.dart';

import '../../history/helpers/fake_history_repository.dart';

class _TestAuth extends AuthController {
  _TestAuth(this._user);
  final AppUser? _user;
  @override
  Future<AppUser?> build() async => _user;
}

class _TestHomeRepo implements HomeRepository {
  _TestHomeRepo({this.streak = 5, this.bestStreak = 5});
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
      unlockedBadges: 1,
      totalBadges: 16,
      dailyMissions: const [],
    );
  }
}

class _TestGamificationRepo implements GamificationRepository {
  _TestGamificationRepo(this._badges);
  final List<AppBadge> _badges;

  @override
  Future<List<AppBadge>> getBadges() async => _badges;

  @override
  Future<List<Mission>> getMissions() async => const [];
}

AppBadge _badge(String id, String name, {required bool open}) => AppBadge(
  id: id,
  nama: name,
  deskripsi: 'Deskripsi $name',
  kategori: 'umum',
  iconKey: 'star',
  progres: open ? 1 : 0,
  target: 1,
  satuan: 'pemindaian',
  tanggalDiraih: open ? DateTime(2026, 11, 20) : null,
  hadiahPoin: 20,
);

void main() {
  Future<Widget> buildCustomizationApp({
    required AppUser user,
    required FakeHistoryRepository historyRepo,
    required List<AppBadge> badges,
    int streak = 5,
    int bestStreak = 5,
    Map<String, Object> initialPrefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    final prefs = await SharedPreferences.getInstance();

    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        historyRepositoryProvider.overrideWithValue(historyRepo),
        homeRepositoryProvider.overrideWithValue(
          _TestHomeRepo(streak: streak, bestStreak: bestStreak),
        ),
        gamificationRepositoryProvider.overrideWithValue(
          _TestGamificationRepo(badges),
        ),
        authControllerProvider.overrideWith(() => _TestAuth(user)),
      ],
      child: const MaterialApp(home: ProfileCustomizationScreen()),
    );
  }

  testWidgets(
    'Menampilkan Live Preview, checklist Border 1/3, dan 2 progress bar Banner terkunci',
    (tester) async {
      const user = AppUser(
        id: 'u_locked',
        email: 'baru@example.com',
        displayName: 'Budi',
        isGuest: false,
      );

      await tester.pumpWidget(
        await buildCustomizationApp(
          user: user,
          historyRepo: FakeHistoryRepository(),
          badges: [_badge('pemilah_pemula', 'Pemilah Pemula', open: false)],
          streak: 12,
          bestStreak: 12,
        ),
      );
      await tester.pumpAndSettle();

      // Header Live Preview & 3 tab tampil.
      expect(find.text('Kustomisasi Profil'), findsOneWidget);
      expect(find.text('Live Preview'), findsOneWidget);
      expect(find.text('Border'), findsOneWidget);
      expect(find.text('Banner'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);

      // Tab Border: 1/3 syarat terpenuhi (hanya login).
      expect(find.text('Tunas Pemula'), findsOneWidget);
      expect(find.text('1/3 selesai'), findsOneWidget);
      expect(find.text('Login dengan akun terdaftar'), findsOneWidget);
      expect(find.text('Melakukan scan sampah pertama'), findsOneWidget);
      expect(find.text('Menyelesaikan daily quest pertama'), findsOneWidget);

      // Ketuk kartu terkunci menampilkan indikator Pratinjau • Terkunci.
      await tester.tap(find.text('Tunas Pemula'));
      await tester.pumpAndSettle();
      expect(find.text('Pratinjau • Terkunci'), findsOneWidget);

      // Pindah ke Tab Banner: menampilkan Level X/50 ATAU Streak Y/60 hari.
      await tester.tap(find.text('Banner'));
      await tester.pumpAndSettle();
      expect(find.text('Aurora Ekosistem'), findsWidgets);
      expect(find.text('Level 1/50'), findsOneWidget);
      expect(find.text('ATAU'), findsOneWidget);
      expect(find.text('Streak 12/60 hari'), findsOneWidget);
    },
  );

  testWidgets(
    'Equip & Unequip Border Pemula, Banner Eksklusif (Streak 60), dan Title di UI',
    (tester) async {
      const uid = 'u_unlocked';
      const user = AppUser(
        id: uid,
        email: 'pro@example.com',
        displayName: 'Siti',
        isGuest: false,
      );
      final historyRepo = FakeHistoryRepository();
      await historyRepo.add(
        HistoryEntry(
          scanKey: 'k1',
          userId: uid,
          wasteType: WasteType.biological,
          confidence: 0.95,
          isUncertain: false,
          pointsEarned: 10,
          createdAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        await buildCustomizationApp(
          user: user,
          historyRepo: historyRepo,
          badges: [
            _badge('pemilah_pemula', 'Pemilah Pemula', open: true),
            _badge('master_kompos', 'Master Kompos', open: false),
          ],
          streak: 60,
          bestStreak: 60,
        ),
      );
      await tester.pumpAndSettle();

      // Tab Border: terbuka 3/3 -> tekan Pasang.
      expect(find.text('Terbuka • 3/3 syarat terpenuhi'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Pasang'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('profile-beginner-border-frame')),
        findsWidgets,
      );
      expect(find.widgetWithText(OutlinedButton, 'Lepas'), findsOneWidget);

      // Tab Banner: terbuka karena Streak 60 -> scroll lalu tekan Pasang.
      await tester.tap(find.text('Banner'));
      await tester.pumpAndSettle();
      final bannerEquipBtn = find.widgetWithText(ElevatedButton, 'Pasang').last;
      await tester.ensureVisible(bannerEquipBtn);
      await tester.pumpAndSettle();
      expect(find.text('Banner Eksklusif Terbuka'), findsOneWidget);
      await tester.tap(bannerEquipBtn);
      await tester.pumpAndSettle();
      expect(find.text('Banner "Aurora Ekosistem" dipasang'), findsOneWidget);

      // Tab Title: pasang Pemilah Pemula -> chip gelar muncul di Live Preview.
      await tester.tap(find.text('Title'));
      await tester.pumpAndSettle();
      final titleEquipBtn = find.widgetWithText(ElevatedButton, 'Pasang').first;
      await tester.ensureVisible(titleEquipBtn);
      await tester.pumpAndSettle();
      await tester.tap(titleEquipBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('profile-title-chip-pemilah_pemula')),
        findsWidgets,
      );

      // Lepas gelar -> tombol kembali ke Pasang.
      final titleUnequipBtn =
          find.widgetWithText(OutlinedButton, 'Lepas').first;
      await tester.ensureVisible(titleUnequipBtn);
      await tester.pumpAndSettle();
      await tester.tap(titleUnequipBtn);
      await tester.pumpAndSettle();
      expect(find.text('Gelar dilepas'), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileScreen menampilkan menu Kustomisasi Profil serta Title & Border terpasang',
    (tester) async {
      const uid = 'u_profile';
      SharedPreferences.setMockInitialValues({
        'profile_customization_v1_$uid':
            '{"equipped_border_id":"$kBeginnerBorderId",'
            '"equipped_banner_id":"$kExclusiveBannerId",'
            '"equipped_title_id":"pemilah_pemula",'
            '"unlocked_borders":["$kBeginnerBorderId"],'
            '"unlocked_banners":["$kExclusiveBannerId"],'
            '"has_completed_daily_quest":true,'
            '"notified_unlocks":["border:$kBeginnerBorderId","banner:$kExclusiveBannerId","title:pemilah_pemula"],'
            '"initialized_notifications":true}',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            historyRepositoryProvider.overrideWithValue(
              FakeHistoryRepository(),
            ),
            homeRepositoryProvider.overrideWithValue(
              _TestHomeRepo(streak: 60, bestStreak: 60),
            ),
            gamificationRepositoryProvider.overrideWithValue(
              _TestGamificationRepo([
                _badge('pemilah_pemula', 'Pemilah Pemula', open: true),
              ]),
            ),
            authControllerProvider.overrideWith(
              () => _TestAuth(
                const AppUser(
                  id: uid,
                  email: 'siti@example.com',
                  displayName: 'Siti',
                  isGuest: false,
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('profile-beginner-border-frame')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('profile-title-chip-pemilah_pemula')),
        findsOneWidget,
      );
      expect(find.text('Kustomisasi Profil'), findsOneWidget);
    },
  );
}
