import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/profile_customization.dart';
import '../domain/profile_customization_repository.dart';

/// Penyimpanan kustomisasi profil lokal berbasis `SharedPreferences`
/// (dipakai mode tamu dan lingkungan test tanpa Firebase).
class GuestProfileCustomizationRepository
    implements ProfileCustomizationRepository {
  GuestProfileCustomizationRepository(this._prefs);

  final SharedPreferences _prefs;

  String _key(String userId) =>
      '${AppConstants.keyCustomizationPrefix}_$userId';

  @override
  Future<ProfileCustomizationState> load(String userId) async {
    final raw = _prefs.getString(_key(userId));
    if (raw == null || raw.isEmpty) return ProfileCustomizationState.empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ProfileCustomizationState.fromMap(decoded);
      }
      if (decoded is Map) {
        return ProfileCustomizationState.fromMap(
          Map<String, dynamic>.from(decoded),
        );
      }
      return ProfileCustomizationState.empty;
    } catch (_) {
      return ProfileCustomizationState.empty;
    }
  }

  @override
  Future<void> save(String userId, ProfileCustomizationState state) async {
    await _prefs.setString(_key(userId), jsonEncode(state.toMap()));
  }
}
