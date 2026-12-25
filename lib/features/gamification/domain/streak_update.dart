import 'progress_calculator.dart';

/// Perubahan streak scan sebelum dan sesudah sebuah pemindaian disimpan.
///
/// Dipakai layar Hasil untuk memutuskan apakah popup "streak bertambah"
/// perlu ditampilkan.
class StreakUpdate {
  const StreakUpdate({required this.previous, required this.current});

  /// Streak tidak diketahui (mis. recompute gagal). Popup tidak ditampilkan.
  const StreakUpdate.unknown()
    : previous = -1,
      current = -1;

  final int previous;
  final int current;

  /// True bila streak benar-benar bertambah pada pemindaian ini.
  ///
  /// Scan pertama (0 -> 1) juga dianggap bertambah.
  bool get increased => current > previous && current > 0;

  @override
  String toString() => 'StreakUpdate($previous -> $current)';

  @override
  bool operator ==(Object other) =>
      other is StreakUpdate &&
      other.previous == previous &&
      other.current == current;

  @override
  int get hashCode => Object.hash(previous, current);
}

/// Apakah nilai streak tersimpan masih boleh dipercaya pada [now].
///
/// Streak hanya ditulis ulang saat ada scan/hapus/migrasi, jadi bila pengguna
/// berhenti memindai beberapa hari nilainya basi. Penanda kesegaran yang
/// dipakai adalah `streak_updated_on` (tanggal recompute terakhir), BUKAN
/// `last_active_date` (tanggal scan terakhir) — tanggal scan bisa berada di
/// masa depan bila jam perangkat pernah dimundurkan, sehingga tidak bisa
/// dipakai sebagai penanda "hari ini".
bool isStoredStreakFresh({
  required String? streakUpdatedOn,
  required String? lastActiveDate,
  required DateTime now,
}) {
  final today = dateKey(now);
  final yesterday = dateKey(now.subtract(const Duration(days: 1)));

  if (streakUpdatedOn != null) {
    return streakUpdatedOn == today || streakUpdatedOn == yesterday;
  }

  // Data lama belum punya `streak_updated_on`. Pakai `last_active_date`
  // sebagai perkiraan; tanggal hari ini, kemarin, atau yang tampak "masa
  // depan" (jam perangkat mundur) tetap dianggap segar.
  if (lastActiveDate == null) return false;
  return lastActiveDate.compareTo(yesterday) >= 0;
}

/// Menentukan perubahan streak dari nilai tersimpan + hasil hitung ulang.
///
/// Nilai `current_streak` yang tersimpan bisa basi: streak hanya ditulis
/// ulang saat ada scan/hapus/migrasi, sedangkan rantai bisa putus karena
/// pengguna tidak memindai beberapa hari. Membandingkan angka basi itu
/// dengan streak baru membuat popup "streak bertambah" tidak muncul saat
/// rantai dimulai ulang (mis. 5 -> 1 dianggap turun).
///
/// Karena itu [storedStreak] hanya dipercaya bila [streakUpdatedOn] memang
/// menyambung dengan hari ini/kemarin. Selain itu rantai dianggap putus
/// sehingga streak sebelumnya 0 dan pemindaian hari ini memulai streak 1.
///
/// Parameter `streak_updated_on` (tanggal recompute terakhir, 'YYYY-MM-DD')
/// ditulis oleh `ProgressionService`. Bila belum ada (data lama), dipakai
/// [lastActiveDate] sebagai perkiraan.
StreakUpdate resolveStreakUpdate({
  required int storedStreak,
  required String? streakUpdatedOn,
  required String? lastActiveDate,
  required int computedStreak,
  required DateTime now,
}) {
  final today = dateKey(now);
  final yesterday = dateKey(now.subtract(const Duration(days: 1)));

  final previous = switch (streakUpdatedOn) {
    // Sudah ada recompute hari ini: streak tidak berubah karena pemindaian ini.
    final d when d == today => computedStreak,
    // Rantai masih menyambung ke hari ini.
    final d when d == yesterday => storedStreak,
    // Belum pernah recompute, atau rantai sudah putus.
    _ => 0,
  };

  return StreakUpdate(previous: previous, current: computedStreak);
}
