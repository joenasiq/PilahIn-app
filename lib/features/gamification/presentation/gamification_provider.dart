import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/guest/guest_progress_store.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/firebase_gamification_repository.dart';
import '../data/guest_gamification_repository.dart';
import '../data/progression_service.dart';
import '../data/points_ledger_service.dart';
import '../domain/badge.dart';
import '../domain/gamification_repository.dart';

/// Repository gamifikasi sesuai sesi aktif:
/// - tamu / belum login -> [GuestGamificationRepository] (turunan lokal)
/// - akun login         -> [FirebaseGamificationRepository] (Firestore)
///
/// Provider ini berganti instance saat auth berubah; konsumen
/// (FutureProvider di bawah) otomatis re-read.
final gamificationRepositoryProvider = Provider<GamificationRepository>((ref) {
  final user = ref.watch(authControllerProvider).value;
  if (user == null || user.isGuest) {
    return GuestGamificationRepository(ref.watch(guestProgressStoreProvider));
  }
  return FirebaseGamificationRepository(
    ref.watch(firebaseFirestoreProvider),
    uid: user.id,
  );
});

/// Layanan recompute gamifikasi akun (null untuk tamu: tidak ada cloud).
/// Dipanggil setelah scan tersimpan (history_provider) dan setelah
/// auto-merge tamu (FirebaseAuthRepository).
final progressionServiceProvider = Provider<ProgressionService?>((ref) {
  final user = ref.watch(authControllerProvider).value;
  if (user == null || user.isGuest) return null;
  return ProgressionService(ref.watch(firebaseFirestoreProvider), uid: user.id);
});

final badgesProvider = FutureProvider.autoDispose<List<AppBadge>>((ref) async {
  final repo = ref.watch(gamificationRepositoryProvider);
  final badges = await repo.getBadges();

  // Badge yang sudah diklaim (mis. streak login 7 hari) dan progres streak
  // login ditumpangkan dari ledger lokal sesuai akun aktif.
  final prefs = ref.watch(sharedPreferencesProvider);
  final userId = ref.watch(currentUserIdProvider);
  final ledger = PointsLedgerService(prefs);
  final claimedIds = await ledger.getClaimedBadgeIds(userId);
  final loginStreak = await ledger.getLoginStreak(userId);

  if (claimedIds.isEmpty && loginStreak == 0) return badges;

  return badges.map((badge) {
    if (claimedIds.contains(badge.id)) {
      if (badge.isOpen) return badge;
      return badge.copyWith(
        progres: badge.target,
        tanggalDiraih: DateTime.now(),
      );
    }
    if (badge.id == AppConstants.loginStreakBadgeId &&
        !badge.isOpen &&
        loginStreak > badge.progres) {
      return badge.copyWith(progres: loginStreak.clamp(0, badge.target));
    }
    return badge;
  }).toList();
});
