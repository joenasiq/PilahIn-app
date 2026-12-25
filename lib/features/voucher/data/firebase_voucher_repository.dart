import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/voucher.dart';
import '../domain/voucher_repository.dart';

/// Repository voucher akun, berbasis Cloud Firestore.
///
/// Voucher yang ditukar disimpan di `users/{uid}/vouchers/{redeemedId}`
/// agar tetap utuh meskipun aplikasi di-reinstall atau pindah perangkat.
class FirebaseVoucherRepository implements VoucherRepository {
  FirebaseVoucherRepository(this._firestore, {required this.uid});

  final FirebaseFirestore _firestore;
  final String uid;

  DocumentReference<Map<String, dynamic>> get _userDoc =>
      _firestore.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> get _vouchers =>
      _firestore.collection('users').doc(uid).collection('vouchers');

  @override
  Future<List<RedeemedVoucher>> getRedeemedVouchers() async {
    final snap = await _vouchers.get();
    final items = <RedeemedVoucher>[];

    for (final doc in snap.docs) {
      try {
        items.add(RedeemedVoucher.fromMap(doc.data()));
      } catch (_) {
        // Abaikan dokumen yang formatnya tidak valid
      }
    }

    items.sort((a, b) => b.redeemedAt.compareTo(a.redeemedAt));
    return items;
  }

  @override
  Future<void> saveRedeemedVoucher(RedeemedVoucher voucher) async {
    final batch = _firestore.batch();

    batch.set(_vouchers.doc(voucher.id), voucher.toMap());
    batch.set(
      _userDoc,
      {'spent_points': FieldValue.increment(voucher.pointsSpent)},
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  @override
  Future<void> markAsUsed(String redeemedId) async {
    await _vouchers.doc(redeemedId).update({'isUsed': true});
  }
}