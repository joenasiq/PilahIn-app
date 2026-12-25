import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/gallery_picker_service.dart';
import '../data/scan_camera_service.dart';

final scanCameraServiceProvider = Provider<ScanCameraService>((ref) {
  return CameraPackageService();
});

final galleryPickerServiceProvider = Provider<GalleryPickerService>((ref) {
  return GalleryPickerService();
});

// Enum untuk status scan
enum ScanStatus {
  initial,
  loading,
  ready,
  permissionDenied,
  error,
  takingPicture,
}

// State untuk ScanController
class ScanState {
  final ScanStatus status;
  final bool isFlashOn;
  final String? errorMessage;

  const ScanState({
    this.status = ScanStatus.initial,
    this.isFlashOn = false,
    this.errorMessage,
  });

  ScanState copyWith({
    ScanStatus? status,
    bool? isFlashOn,
    String? errorMessage,
  }) {
    return ScanState(
      status: status ?? this.status,
      isFlashOn: isFlashOn ?? this.isFlashOn,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class ScanController extends Notifier<ScanState> {
  // Sengaja bukan `late final` agar aman bila provider mengalami rebuild.
  late ScanCameraService _cameraService;
  late GalleryPickerService _galleryService;
  bool _shouldKeepCamera = false;

  @override
  ScanState build() {
    _cameraService = ref.watch(scanCameraServiceProvider);
    _galleryService = ref.watch(galleryPickerServiceProvider);
    return const ScanState();
  }

  Future<void> initializeCamera() async {
    _shouldKeepCamera = true;
    if (state.status == ScanStatus.ready ||
        state.status == ScanStatus.loading ||
        state.status == ScanStatus.takingPicture) {
      return;
    }

    state = state.copyWith(status: ScanStatus.loading);

    try {
      await _cameraService.initialize();

      // Jika user sudah pindah tab saat kamera masih proses inisialisasi.
      if (!_shouldKeepCamera) {
        await _cameraService.dispose();
        state = state.copyWith(status: ScanStatus.initial, isFlashOn: false);
        return;
      }

      state = state.copyWith(status: ScanStatus.ready, errorMessage: null);
    } on CameraException catch (e) {
      if (!_shouldKeepCamera) {
        await _cameraService.dispose();
        state = state.copyWith(status: ScanStatus.initial, isFlashOn: false);
        return;
      }
      if (e.code == 'CameraAccessDenied' ||
          e.code == 'CameraAccessDeniedWithoutPrompt') {
        state = state.copyWith(status: ScanStatus.permissionDenied);
      } else {
        state = state.copyWith(
          status: ScanStatus.error,
          errorMessage: 'Gagal menginisialisasi kamera: ${e.description}',
        );
      }
    } catch (e) {
      if (!_shouldKeepCamera) {
        await _cameraService.dispose();
        state = state.copyWith(status: ScanStatus.initial, isFlashOn: false);
        return;
      }
      state = state.copyWith(
        status: ScanStatus.error,
        errorMessage: 'Terjadi kesalahan: $e',
      );
    }
  }

  Future<void> disposeCamera({bool fromLifecycle = false}) async {
    // Saat dialog izin kamera Android muncul, sistem memicu inactive/paused
    // di tengah proses initialize(). Abaikan agar kamera langsung menyala
    // begitu user menekan Allow.
    if (fromLifecycle &&
        (state.status == ScanStatus.loading ||
            state.status == ScanStatus.takingPicture)) {
      return;
    }

    _shouldKeepCamera = false;

    if (state.status == ScanStatus.initial ||
        state.status == ScanStatus.error ||
        state.status == ScanStatus.permissionDenied) {
      return;
    }

    // Jika masih loading lalu user pindah tab, biarkan initializeCamera()
    // yang menjalankan dispose begitu proses init selesai.
    if (state.status == ScanStatus.loading) {
      return;
    }

    state = state.copyWith(status: ScanStatus.initial, isFlashOn: false);
    await _cameraService.dispose();
  }

  Future<void> toggleFlash() async {
    if (state.status != ScanStatus.ready) return;

    final newFlashState = !state.isFlashOn;
    await _cameraService.setFlash(newFlashState);
    state = state.copyWith(isFlashOn: newFlashState);
  }

  Future<String?> takePicture() async {
    if (state.status != ScanStatus.ready) return null;

    state = state.copyWith(status: ScanStatus.takingPicture);
    try {
      final path = await _cameraService.takePicture();
      // Matikan flash setelah foto jika menyala
      if (state.isFlashOn) {
        await _cameraService.setFlash(false);
      }
      state = state.copyWith(
        status: ScanStatus.ready,
        isFlashOn: false,
      );
      return path;
    } catch (e) {
      state = state.copyWith(
        status: ScanStatus.ready,
        errorMessage: 'Gagal mengambil foto: $e',
      );
      return null;
    }
  }

  Future<String?> pickFromGallery() async {
    return await _galleryService.pickImage();
  }
}

final scanControllerProvider =
    NotifierProvider<ScanController, ScanState>(ScanController.new);