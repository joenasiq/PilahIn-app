import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../gamification/data/points_ledger_service.dart';
import '../../gamification/presentation/user_progress_provider.dart';
import '../data/voucher_repository.dart';
import '../domain/voucher.dart';

final voucherRepositoryProvider = Provider<VoucherRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return VoucherRepository(prefs);
});

/// Daftar voucher yang sudah ditukar oleh akun aktif.
final redeemedVouchersProvider =
    FutureProvider.autoDispose<List<RedeemedVoucher>>((ref) async {
      final userId = ref.watch(currentUserIdProvider);
      final repo = ref.watch(voucherRepositoryProvider);
      return repo.getRedeemedVouchers(userId);
    });

String _generateVoucherCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rng = Random();
  String block(int length) =>
      List.generate(length, (_) => chars[rng.nextInt(chars.length)]).join();
  return 'PLH-${block(4)}-${block(4)}';
}

/// Menukar poin pengguna aktif dengan [voucher].
/// Saldo poin berkurang lewat `spentPoints`, sementara Level tetap aman.
Future<RedeemResult> redeemVoucher(
  WidgetRef ref, {
  required Voucher voucher,
}) async {
  final userId = ref.read(currentUserIdProvider);
  final progress = await ref.read(userProgressProvider.future);

  if (progress.availablePoints < voucher.pointsCost) {
    final kurang = voucher.pointsCost - progress.availablePoints;
    return RedeemResult(
      success: false,
      message: 'Poin belum cukup (kurang $kurang poin lagi).',
    );
  }

  final prefs = ref.read(sharedPreferencesProvider);
  final ledger = PointsLedgerService(prefs);
  final repo = ref.read(voucherRepositoryProvider);

  final now = DateTime.now();
  final redeemed = RedeemedVoucher(
    id: '${voucher.id}_${now.millisecondsSinceEpoch}',
    voucherId: voucher.id,
    title: voucher.title,
    partner: voucher.partner,
    code: _generateVoucherCode(),
    pointsSpent: voucher.pointsCost,
    redeemedAt: now,
    expiresAt: now.add(Duration(days: voucher.validityDays)),
  );

  await ledger.addSpentPoints(userId, voucher.pointsCost);
  await repo.saveRedeemedVoucher(userId, redeemed);

  ref.invalidate(userProgressProvider);
  ref.invalidate(redeemedVouchersProvider);

  return RedeemResult(
    success: true,
    message: 'Berhasil menukar ${voucher.title}!',
    redeemedVoucher: redeemed,
  );
}

/// Menandai voucher milik akun aktif sebagai sudah digunakan.
Future<void> markVoucherUsed(
  WidgetRef ref, {
  required String redeemedId,
}) async {
  final userId = ref.read(currentUserIdProvider);
  final repo = ref.read(voucherRepositoryProvider);
  await repo.markAsUsed(userId, redeemedId);
  ref.invalidate(redeemedVouchersProvider);
}