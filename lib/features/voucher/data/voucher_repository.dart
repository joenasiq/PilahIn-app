import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/voucher.dart';

/// Penyimpanan daftar voucher yang sudah ditukar per akun (`userId`).
class VoucherRepository {
  final SharedPreferences _prefs;

  VoucherRepository(this._prefs);

  static String _storageKey(String userId) =>
      'pilahin_redeemed_vouchers_$userId';

  /// Mengambil daftar voucher milik [userId] (urut terbaru di atas).
  Future<List<RedeemedVoucher>> getRedeemedVouchers(String userId) async {
    final rawList = _prefs.getStringList(_storageKey(userId)) ?? const [];
    final items = <RedeemedVoucher>[];

    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          items.add(RedeemedVoucher.fromMap(decoded));
        }
      } catch (_) {
        // Abaikan entri korup agar daftar tetap tampil
      }
    }

    items.sort((a, b) => b.redeemedAt.compareTo(a.redeemedAt));
    return items;
  }

  /// Menyimpan voucher baru ke daftar milik [userId].
  Future<void> saveRedeemedVoucher(
    String userId,
    RedeemedVoucher voucher,
  ) async {
    final existing = await getRedeemedVouchers(userId);
    final updated = [voucher, ...existing];
    await _saveAll(userId, updated);
  }

  /// Menandai voucher tertentu sudah dipakai.
  Future<void> markAsUsed(String userId, String redeemedId) async {
    final existing = await getRedeemedVouchers(userId);
    final updated = existing
        .map((v) => v.id == redeemedId ? v.copyWith(isUsed: true) : v)
        .toList();
    await _saveAll(userId, updated);
  }

  Future<void> _saveAll(String userId, List<RedeemedVoucher> items) async {
    final encoded = items.map((v) => jsonEncode(v.toMap())).toList();
    await _prefs.setStringList(_storageKey(userId), encoded);
  }
}