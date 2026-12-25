import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/profile_customization.dart';
import '../domain/profile_customization_repository.dart';

/// Penyimpanan kustomisasi profil akun login di Firestore (`users/{uid}.customization`).
///
/// Field map diletakkan langsung di dokumen `users/{uid}` agar tidak menambah
/// operasi read baru dan langsung tercakup aturan `users/{uid}/{document=**}`.
class FirebaseProfileCustomizationRepository
    implements ProfileCustomizationRepository {
  FirebaseProfileCustomizationRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _doc(String userId) =>
      _firestore.collection('users').doc(userId);

  @override
  Future<ProfileCustomizationState> load(String userId) async {
    try {
      final snap = await _doc(userId).get();
      final raw = snap.data()?['customization'];
      if (raw is Map<String, dynamic>) {
        return ProfileCustomizationState.fromMap(raw);
      }
      if (raw is Map) {
        return ProfileCustomizationState.fromMap(
          Map<String, dynamic>.from(raw),
        );
      }
      return ProfileCustomizationState.empty;
    } catch (e) {
      developer.log('Gagal memuat kustomisasi profil dari Firestore: $e');
      return ProfileCustomizationState.empty;
    }
  }

  @override
  Future<void> save(String userId, ProfileCustomizationState state) async {
    final payload = state.toMap()
      ..['updated_at'] = FieldValue.serverTimestamp();
    await _doc(userId).set(
      {'customization': payload},
      SetOptions(merge: true),
    );
  }
}
