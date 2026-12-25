import 'profile_customization.dart';

/// Kontrak penyimpanan data kustomisasi profil (Border, Banner, Title).
abstract class ProfileCustomizationRepository {
  Future<ProfileCustomizationState> load(String userId);
  Future<void> save(String userId, ProfileCustomizationState state);
}
