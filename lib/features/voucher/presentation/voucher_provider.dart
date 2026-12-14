import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../gamification/presentation/user_progress_provider.dart';
import '../data/firebase_voucher_repository.dart';
import '../domain/voucher.dart';
import '../domain/voucher_repository.dart';

/// Repository voucher hanya aktif untuk akun terdaftar (null untuk tamu
/// atau lingkungan test tanpa inisialisasi Firebase).
final voucherRepositoryProvider = Provider<VoucherRepository?>((ref) {
  final user = ref.watch(authControllerProvider).value;
  if (user == null || user.isGuest || Firebase.apps.isEmpty) return null;

  return FirebaseVoucherRepository(
    ref.watch(firebaseFirestoreProvider),
    uid: user.id,
  );
});

/// Daftar voucher yang sudah ditukar oleh akun aktif (kosong untuk tamu).
final redeemedVouchersProvider =
    FutureProvider.autoDispose<List<RedeemedVoucher>>((ref) async {
      final repo = ref.watch(voucherRepositoryProvider);
      if (repo == null) return const [];
      return repo.getRedeemedVouchers();
    });

String _generateVoucherCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rng = Random();
  String block(int length) =>
      List.generate(length, (_) => chars[rng.nextInt(chars.length)]).join();
  return 'PLH-${block(4)}-${block(4)}';
}

/// Menukar poin akun terdaftar dengan [voucher].
Future<RedeemResult> redeemVoucher(
  WidgetRef ref, {
  required Voucher voucher,
}) async {
  final repo = ref.read(voucherRepositoryProvider);
  if (repo == null) {
    return const RedeemResult(
      success: false,
      message: 'Daftar akun terlebih dahulu untuk menukar voucher.',
    );
  }

  final progress = await ref.read(userProgressProvider.future);
  if (progress.availablePoints < voucher.pointsCost) {
    final kurang = voucher.pointsCost - progress.availablePoints;
    return RedeemResult(
      success: false,
      message: 'Poin belum cukup (kurang $kurang poin lagi).',
    );
  }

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

  try {
    await repo.saveRedeemedVoucher(redeemed);
  } catch (_) {
    return const RedeemResult(
      success: false,
      message: 'Gagal menyimpan penukaran. Periksa koneksi internetmu.',
    );
  }

  ref.invalidate(redeemedVouchersProvider);
  ref.invalidate(userProgressProvider);

  return RedeemResult(
    success: true,
    message: 'Berhasil menukar ${voucher.title}!',
    redeemedVoucher: redeemed,
  );
}

/// Menandai voucher milik akun terdaftar sebagai sudah digunakan.
Future<void> markVoucherUsed(
  WidgetRef ref, {
  required String redeemedId,
}) async {
  final repo = ref.read(voucherRepositoryProvider);
  if (repo == null) return;
  await repo.markAsUsed(redeemedId);
  ref.invalidate(redeemedVouchersProvider);
}