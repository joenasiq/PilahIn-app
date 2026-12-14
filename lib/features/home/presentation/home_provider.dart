import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../../core/guest/guest_progress_store.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../gamification/domain/reference_data.dart';
import '../../gamification/domain/user_progress.dart';
import '../../gamification/presentation/user_progress_provider.dart';
import '../data/firebase_home_repository.dart';
import '../data/guest_home_repository.dart';
import '../data/home_repository.dart';
import '../domain/home_summary.dart';

/// Repository beranda sesuai sesi aktif:
/// - tamu / belum login -> [GuestHomeRepository] (turunan lokal)
/// - akun login         -> [FirebaseHomeRepository] (Firestore)
final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  final user = ref.watch(authControllerProvider).value;
  if (user == null || user.isGuest) {
    return GuestHomeRepository(ref.watch(guestProgressStoreProvider));
  }
  return FirebaseHomeRepository(
    ref.watch(firebaseFirestoreProvider),
    uid: user.id,
  );
});

final homeSummaryProvider = FutureProvider.autoDispose<HomeSummary>((
  ref,
) async {
  final user = ref.watch(authControllerProvider).value;
  if (user == null) {
    return HomeSummary(
      userName: 'Tamu',
      levelName: kLevels.first.name,
      level: kLevels.first.level,
      points: 0,
      pointsToNextLevel: nextLevelMinPoints(0) ?? 0,
      streakDays: 0,
      unlockedBadges: 0,
      totalBadges: kBadges.length,
      dailyMissions: const [],
    );
  }

  final repository = ref.watch(homeRepositoryProvider);
  final isDemoOrGuest = ref.watch(isDemoOrGuestProvider);
  UserProgress progress;
  try {
    progress = await ref.watch(userProgressProvider.future);
  } on StateError catch (e) {
    if (!ref.mounted) {
      return HomeSummary(
        userName: user.isGuest ? 'Tamu' : user.displayName,
        levelName: kLevels.first.name,
        level: kLevels.first.level,
        points: 0,
        pointsToNextLevel: nextLevelMinPoints(0) ?? 0,
        streakDays: 0,
        unlockedBadges: 0,
        totalBadges: kBadges.length,
        dailyMissions: const [],
      );
    }
    if (e.message.contains('disposed during loading state')) {
      progress = const UserProgress(
        basePoints: 0,
        scanPoints: 0,
        loginPoints: 0,
        badgePoints: 0,
        pointsToday: 0,
      );
    } else {
      rethrow;
    }
  }

  final userName = user.isGuest ? 'Tamu' : user.displayName;

  final summary = await repository.getHomeSummary(
    userName: userName,
    isDemoOrGuest: isDemoOrGuest,
  );

  // Poin, level, dan sisa poin ke level berikutnya dihitung konsisten dari
  // total poin dinamis (riwayat + hadiah login + klaim misi) agar kartu level
  // dan syarat buka foto profil tidak meleset dari angka poin yang tampil.
  final totalPoints = progress.totalPoints;
  final levelInfo = levelForPoints(totalPoints);
  final nextMin = nextLevelMinPoints(totalPoints);

  return summary.copyWith(
    points: totalPoints,
    level: levelInfo.level,
    levelName: levelInfo.name,
    pointsToNextLevel: nextMin != null ? nextMin - totalPoints : 0,
  );
});
