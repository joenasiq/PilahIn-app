import 'package:cloud_firestore/cloud_firestore.dart';

import '../../gamification/domain/progress_calculator.dart';
import '../../gamification/domain/reference_data.dart';
import '../../gamification/domain/streak_update.dart';
import '../domain/daily_mission.dart';
import '../domain/home_summary.dart';
import 'home_repository.dart';

/// Repository beranda akun, berbasis Firestore.
///
/// Poin & streak diambil dari `users/{uid}` (cache hasil recompute oleh
/// `ProgressionService`); hitungan badge terbuka + misi harian hari ini
/// dibaca dari subcollection. Jika user baru (belum pernah recompute),
/// semua field di-fallback ke 0.
class FirebaseHomeRepository implements HomeRepository {
  FirebaseHomeRepository(this._firestore, {required this.uid});

  final FirebaseFirestore _firestore;
  final String uid;

  @override
  Future<HomeSummary> getHomeSummary({
    required String userName,
    bool isDemoOrGuest = false,
  }) async {
    final now = DateTime.now();

    final userSnap = await _firestore.collection('users').doc(uid).get();
    final userData = userSnap.data() ?? const <String, dynamic>{};
    final points = (userData['total_points'] as int?) ?? 0;
    // `current_streak` hanya ditulis ulang saat ada scan/hapus, jadi bisa basi
    // bila rantai putus tanpa recompute. Pakai penanda kesegaran
    // `streak_updated_on` (bukan `last_active_date`, yang bisa bertanggal
    // masa depan saat jam perangkat dimundurkan).
    final storedStreak = (userData['current_streak'] as int?) ?? 0;
    final streak = isStoredStreakFresh(
      streakUpdatedOn: userData['streak_updated_on'] as String?,
      lastActiveDate: userData['last_active_date'] as String?,
      now: now,
    )
        ? storedStreak
        : 0;
    final storedBest = (userData['best_streak'] as int?) ?? 0;
    final bestStreak = storedBest > streak ? storedBest : streak;

    final badgesSnap =
        await _firestore.collection('users').doc(uid).collection('badges').get();
    final unlockedBadges =
        badgesSnap.docs.where((d) => d.data()['unlocked_at'] != null).length;

    // Kartu misi beranda hanya menampilkan misi harian hari ini.
    final missionsSnap =
        await _firestore.collection('users').doc(uid).collection('missions').get();
    final dailyMissions = <DailyMission>[];
    for (final def in kMissions) {
      if (def.period != 'harian') continue;
      final periodStart = dateKey(now);
      final doc = missionsSnap.docs
          .where((d) => d.id == '${def.code}_$periodStart')
          .firstOrNull;
      final data = doc?.data() ?? const <String, dynamic>{};
      final progress = (data['progress'] as int?) ?? 0;
      final status = (data['status'] as String?) ?? 'berjalan';
      dailyMissions.add(
        DailyMission(
          title: def.title,
          currentProgress: progress > def.target ? def.target : progress,
          targetProgress: def.target,
          rewardPoints: def.rewardPoints,
          status: status == 'selesai-diklaim' ? 'Selesai' : 'Berjalan',
        ),
      );
    }

    final level = levelForPoints(points);
    final next = nextLevelMinPoints(points);
    return HomeSummary(
      userName: userName,
      levelName: level.name,
      level: level.level,
      points: points,
      pointsToNextLevel: next != null ? next - points : 0,
      streakDays: streak,
      bestStreakDays: bestStreak,
      unlockedBadges: unlockedBadges,
      totalBadges: kBadges.length,
      dailyMissions: dailyMissions,
    );
  }
}
