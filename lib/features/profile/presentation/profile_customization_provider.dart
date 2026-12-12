import 'dart:developer' as developer;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../gamification/data/points_ledger_service.dart';
import '../../gamification/domain/badge.dart';
import '../../gamification/domain/mission.dart';
import '../../gamification/domain/reference_data.dart';
import '../../gamification/presentation/gamification_provider.dart';
import '../../gamification/presentation/mission_provider.dart';
import '../../history/presentation/history_provider.dart';
import '../../home/domain/home_summary.dart';
import '../../home/presentation/home_provider.dart';
import '../data/firebase_profile_customization_repository.dart';
import '../data/guest_profile_customization_repository.dart';
import '../domain/profile_customization.dart';
import '../domain/profile_customization_repository.dart';

/// Repository kustomisasi profil sesuai sesi aktif:
/// - tamu / lingkungan test tanpa Firebase -> [GuestProfileCustomizationRepository]
/// - akun login (Android/Firebase aktif)   -> [FirebaseProfileCustomizationRepository]
final profileCustomizationRepositoryProvider =
    Provider<ProfileCustomizationRepository>((ref) {
  final user = ref.watch(authControllerProvider).value;
  if (user == null || user.isGuest || Firebase.apps.isEmpty) {
    return GuestProfileCustomizationRepository(
      ref.watch(sharedPreferencesProvider),
    );
  }
  return FirebaseProfileCustomizationRepository(
    ref.watch(firebaseFirestoreProvider),
  );
});

/// Mengelola state kustomisasi profil (Border, Banner, Title), evaluasi
/// auto-unlock dari seluruh event gamifikasi, dan antrean toast unlock baru.
class ProfileCustomizationNotifier
    extends AsyncNotifier<ProfileCustomizationSnapshot> {
  @override
  Future<ProfileCustomizationSnapshot> build() async {
    final authState = ref.watch(authControllerProvider);
    final user = authState.value;
    final userId = ref.watch(currentUserIdProvider);
    final repo = ref.watch(profileCustomizationRepositoryProvider);

    // Jangan evaluasi unlock/toast saat belum login (halaman login/register)
    // atau saat sesi sedang transisi (loading login/logout).
    if (authState.isLoading || user == null) {
      final stored = await repo.load(userId);
      final evaluation = evaluateCustomizationUnlocks(
        stored: stored,
        isLoggedIn: false,
        totalScans: 0,
        completedDailyQuestNow: false,
        currentLevel: 1,
        bestStreakDays: 0,
        badges: _fallbackLockedBadges(),
      );
      return ProfileCustomizationSnapshot(
        state: stored,
        borderProgress: evaluation.borderProgress,
        bannerProgress: evaluation.bannerProgress,
        titles: evaluation.titles,
        pendingToasts: const [],
      );
    }

    final historyRepo = ref.watch(historyRepositoryProvider);
    final prefs = ref.watch(sharedPreferencesProvider);

    // Pantau perubahan riwayat agar scan pertama/hapus langsung dievaluasi.
    ref.watch(historyNotifierProvider);

    HomeSummary? homeSummary;
    try {
      homeSummary = await ref.watch(homeSummaryProvider.future);
    } catch (_) {
      homeSummary = null;
    }

    List<Mission> dailyMissions;
    try {
      dailyMissions = await ref.watch(dailyMissionsProvider.future);
    } catch (_) {
      dailyMissions = const [];
    }

    List<AppBadge> badges;
    try {
      badges = await ref.watch(badgesProvider.future);
    } catch (_) {
      badges = _fallbackLockedBadges();
    }

    final stored = await repo.load(userId);

    int totalScans = 0;
    try {
      totalScans = await historyRepo.count(userId: userId);
    } catch (_) {
      totalScans = 0;
    }

    final claimedMissionKeys = await PointsLedgerService(
      prefs,
    ).getClaimedMissionKeys(userId);
    final hasClaimedDaily = claimedMissionKeys.any(
      (key) => key.startsWith('daily_'),
    );
    final hasCompletedDailyToday = dailyMissions.any(
      (m) => m.status == 'selesai' || m.status == 'selesai-diklaim',
    );

    final isLoggedIn = !user.isGuest;
    final currentLevel = homeSummary?.level ?? 1;
    final bestStreak =
        homeSummary?.bestStreakDays ?? homeSummary?.streakDays ?? 0;

    final evaluation = evaluateCustomizationUnlocks(
      stored: stored,
      isLoggedIn: isLoggedIn,
      totalScans: totalScans,
      completedDailyQuestNow: hasClaimedDaily || hasCompletedDailyToday,
      currentLevel: currentLevel,
      bestStreakDays: bestStreak,
      badges: badges,
    );

    if (evaluation.stateChanged) {
      try {
        await repo.save(userId, evaluation.updatedState);
      } catch (e) {
        developer.log('Gagal menyimpan status unlock kustomisasi: $e');
      }
    }

    return ProfileCustomizationSnapshot(
      state: evaluation.updatedState,
      borderProgress: evaluation.borderProgress,
      bannerProgress: evaluation.bannerProgress,
      titles: evaluation.titles,
      pendingToasts: evaluation.newUnlocks,
    );
  }

  /// Pasang (`borderId != null`) atau lepas (`borderId == null`) border avatar.
  Future<bool> equipBorder(String? borderId) async {
    final current = state.value;
    if (current == null) return false;
    if (borderId != null) {
      if (borderId != kBeginnerBorderId || !current.isBeginnerBorderUnlocked) {
        return false;
      }
    }

    final updatedState = borderId == null
        ? current.state.copyWith(clearEquippedBorder: true)
        : current.state.copyWith(equippedBorderId: borderId);

    await _persistAndEmit(current, updatedState);
    return true;
  }

  /// Pasang (`bannerId != null && bannerId != 'default'`) atau lepas banner.
  Future<bool> equipBanner(String? bannerId) async {
    final current = state.value;
    if (current == null) return false;
    final normalized = (bannerId == null || bannerId == 'default')
        ? null
        : bannerId;
    if (normalized != null) {
      if (normalized != kExclusiveBannerId ||
          !current.isExclusiveBannerUnlocked) {
        return false;
      }
    }

    final updatedState = normalized == null
        ? current.state.copyWith(clearEquippedBanner: true)
        : current.state.copyWith(equippedBannerId: normalized);

    await _persistAndEmit(current, updatedState);
    return true;
  }

  /// Pasang (`titleId != null`) atau lepas (`titleId == null`) title dari badge.
  Future<bool> equipTitle(String? titleId) async {
    final current = state.value;
    if (current == null) return false;
    if (titleId != null) {
      final isUnlocked = current.titles.any(
        (t) => t.id == titleId && t.isUnlocked,
      );
      if (!isUnlocked) return false;
    }

    final updatedState = titleId == null
        ? current.state.copyWith(clearEquippedTitle: true)
        : current.state.copyWith(equippedTitleId: titleId);

    await _persistAndEmit(current, updatedState);
    return true;
  }

  /// Dipanggil saat misi harian selesai/diklaim agar status tercatat permanen
  /// dan memicu evaluasi auto-unlock Border Pemula.
  Future<void> markDailyQuestCompleted() async {
    final userId = ref.read(currentUserIdProvider);
    final repo = ref.read(profileCustomizationRepositoryProvider);
    final current = state.value;

    if (current != null && !current.state.hasCompletedDailyQuest) {
      final updated = current.state.copyWith(hasCompletedDailyQuest: true);
      try {
        await repo.save(userId, updated);
      } catch (e) {
        developer.log('Gagal mencatat status daily quest selesai: $e');
      }
    }
    ref.invalidateSelf();
  }

  /// Kosongkan antrean toast setelah notifikasi ditampilkan ke pengguna.
  void consumePendingToasts() {
    final current = state.value;
    if (current == null || current.pendingToasts.isEmpty) return;
    state = AsyncValue.data(current.copyWith(pendingToasts: const []));
  }

  Future<void> _persistAndEmit(
    ProfileCustomizationSnapshot current,
    ProfileCustomizationState updatedState,
  ) async {
    final userId = ref.read(currentUserIdProvider);
    final repo = ref.read(profileCustomizationRepositoryProvider);
    state = AsyncValue.data(current.copyWith(state: updatedState));
    try {
      await repo.save(userId, updatedState);
    } catch (e) {
      developer.log('Gagal menyimpan pilihan kustomisasi profil: $e');
    }
  }

  static List<AppBadge> _fallbackLockedBadges() {
    return kBadges
        .map(
          (def) => AppBadge(
            id: def.code,
            nama: def.name,
            deskripsi: def.description,
            kategori: def.category,
            iconKey: def.iconKey,
            progres: 0,
            target: def.target,
            satuan: def.unit,
            hadiahPoin: def.rewardPoints,
          ),
        )
        .toList();
  }
}

final profileCustomizationProvider =
    AsyncNotifierProvider<
      ProfileCustomizationNotifier,
      ProfileCustomizationSnapshot
    >(ProfileCustomizationNotifier.new);
