import 'package:flutter_test/flutter_test.dart';
import 'package:pilahin_app/features/gamification/domain/streak_update.dart';

void main() {
  group('StreakUpdate', () {
    test('0 -> 1 (scan pertama) dianggap bertambah', () {
      const update = StreakUpdate(previous: 0, current: 1);

      expect(update.increased, isTrue);
    });

    test('1 -> 2 dianggap bertambah', () {
      expect(const StreakUpdate(previous: 1, current: 2).increased, isTrue);
    });

    test('1 -> 1 tidak bertambah', () {
      expect(const StreakUpdate(previous: 1, current: 1).increased, isFalse);
    });

    test('2 -> 1 (streak putus) tidak bertambah', () {
      expect(const StreakUpdate(previous: 2, current: 1).increased, isFalse);
    });

    test('unknown tidak pernah bertambah', () {
      expect(const StreakUpdate.unknown().increased, isFalse);
    });
  });

  group('resolveStreakUpdate', () {
    // Tanggal tetap supaya hasilnya deterministik.
    final now = DateTime(2026, 12, 12, 10, 0);

    test('rantai putus: nilai tersimpan basi 5 tidak menahan popup 0 -> 1', () {
      final update = resolveStreakUpdate(
        storedStreak: 5,
        streakUpdatedOn: '2026-12-08', // 4 hari lalu, rantai sudah putus
        lastActiveDate: '2026-12-08',
        computedStreak: 1,
        now: now,
      );

      expect(update.previous, 0);
      expect(update.current, 1);
      expect(update.increased, isTrue);
    });

    test('rantai lanjut: recompute kemarin menaikkan streak 5 -> 6', () {
      final update = resolveStreakUpdate(
        storedStreak: 5,
        streakUpdatedOn: '2026-12-11',
        lastActiveDate: '2026-12-11',
        computedStreak: 6,
        now: now,
      );

      expect(update.previous, 5);
      expect(update.current, 6);
      expect(update.increased, isTrue);
    });

    test('scan kedua di hari yang sama tidak memunculkan popup', () {
      final update = resolveStreakUpdate(
        storedStreak: 6,
        streakUpdatedOn: '2026-12-12',
        lastActiveDate: '2026-12-12',
        computedStreak: 6,
        now: now,
      );

      expect(update.increased, isFalse);
    });

    test('akun baru tanpa penanda apa pun: 0 -> 1', () {
      final update = resolveStreakUpdate(
        storedStreak: 0,
        streakUpdatedOn: null,
        lastActiveDate: null,
        computedStreak: 1,
        now: now,
      );

      expect(update.increased, isTrue);
    });

    test('streak masih 0 (belum ada scan) tidak memunculkan popup', () {
      final update = resolveStreakUpdate(
        storedStreak: 0,
        streakUpdatedOn: null,
        lastActiveDate: null,
        computedStreak: 0,
        now: now,
      );

      expect(update.increased, isFalse);
    });
  });

  group('isStoredStreakFresh', () {
    final now = DateTime(2026, 12, 12, 10, 0);

    test('recompute hari ini dianggap segar', () {
      expect(
        isStoredStreakFresh(
          streakUpdatedOn: '2026-12-12',
          lastActiveDate: '2026-12-12',
          now: now,
        ),
        isTrue,
      );
    });

    test('recompute kemarin dianggap segar (rantai masih mungkin hidup)', () {
      expect(
        isStoredStreakFresh(
          streakUpdatedOn: '2026-12-11',
          lastActiveDate: '2026-12-11',
          now: now,
        ),
        isTrue,
      );
    });

    test('recompute 3 hari lalu dianggap basi', () {
      expect(
        isStoredStreakFresh(
          streakUpdatedOn: '2026-12-09',
          lastActiveDate: '2026-12-09',
          now: now,
        ),
        isFalse,
      );
    });

    test('jam mundur: last_active_date masa depan tetap dipercaya (data lama)',
        () {
      // Kasus nyata: jam perangkat dimundurkan sehingga scan lama bertanggal
      // 2026-12-12 sementara "hari ini" 2026-12-09.
      final rolledBack = DateTime(2026, 12, 9, 16, 58);
      expect(
        isStoredStreakFresh(
          streakUpdatedOn: null,
          lastActiveDate: '2026-12-12',
          now: rolledBack,
        ),
        isTrue,
      );
    });

    test('data lama tanpa penanda sama sekali dianggap basi', () {
      expect(
        isStoredStreakFresh(
          streakUpdatedOn: null,
          lastActiveDate: null,
          now: now,
        ),
        isFalse,
      );
    });
  });
}
