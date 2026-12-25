import 'points_policy.dart';

/// Ringkasan poin akun yang dihitung dinamis dari riwayat & penyimpanan lokal.
class UserProgress {
  final int basePoints;
  final int scanPoints;
  final int loginPoints;
  final int badgePoints;
  final int missionPoints;

  /// Total poin yang sudah ditukar menjadi voucher.
  final int spentPoints;

  final int pointsToday;
  final int dailyLimit;

  const UserProgress({
    required this.basePoints,
    required this.scanPoints,
    required this.loginPoints,
    required this.badgePoints,
    required this.pointsToday,
    this.missionPoints = 0,
    this.spentPoints = 0,
    this.dailyLimit = PointsPolicy.dailyLimit,
  });

  /// Total akumulasi XP/poin (dipakai untuk Level agar tidak turun saat redeem).
  int get totalPoints =>
      basePoints + scanPoints + loginPoints + badgePoints + missionPoints;

  /// Saldo poin aktif yang bisa ditukar menjadi voucher.
  int get availablePoints {
    final available = totalPoints - spentPoints;
    return available < 0 ? 0 : available;
  }

  int get remainingToday {
    final remaining = dailyLimit - pointsToday;
    return remaining < 0 ? 0 : remaining;
  }
}