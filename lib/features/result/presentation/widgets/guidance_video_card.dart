import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Kartu pemutar video YouTube panduan pengolahan sampah.
/// Mendukung embed 16:9, tombol Buka di YouTube, fallback thumbnail saat error,
/// dan pause otomatis saat aplikasi masuk background/dispose.
class GuidanceVideoCard extends StatefulWidget {
  final String videoId;
  final String title;

  const GuidanceVideoCard({
    super.key,
    required this.videoId,
    required this.title,
  });

  @override
  State<GuidanceVideoCard> createState() => _GuidanceVideoCardState();
}

class _GuidanceVideoCardState extends State<GuidanceVideoCard>
    with WidgetsBindingObserver {
  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _playerSub;
  bool _hasError = false;
  int _retryCount = 0;

  String get _thumbnailUrl =>
      'https://img.youtube.com/vi/${widget.videoId}/hqdefault.jpg';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initController();
  }

  void _initController() {
    try {
      final controller = YoutubePlayerController.fromVideoId(
        videoId: widget.videoId,
        autoPlay: false,
        params: const YoutubePlayerParams(
          // Wajib di Android WebView agar tidak terkena YouTube Error 152 / 153
          origin: 'https://www.youtube-nocookie.com',
          showControls: true,
          showFullscreenButton: true,
          mute: false,
          enableCaption: true,
          captionLanguage: 'id',
          strictRelatedVideos: true,
        ),
      );
      _controller = controller;
      _hasError = false;

      _playerSub = controller.listen((value) {
        if (value.hasError && !_hasError && mounted) {
          debugPrint(
            'YouTube Player Error (${widget.videoId}): ${value.error}',
          );
          setState(() {
            _hasError = true;
          });
        }
      });
    } catch (_) {
      // Fallback bila platform WebView tidak tersedia (mis. lingkungan widget test).
      _controller = null;
      _hasError = true;
    }
  }

  @override
  void didUpdateWidget(covariant GuidanceVideoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _recreateController();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller?.pauseVideo();
    }
  }

  Future<void> _recreateController() async {
    await _playerSub?.cancel();
    await _controller?.close();
    if (!mounted) return;
    _initController();
    setState(() {
      _retryCount++;
    });
  }

  Future<void> _openInYoutube() async {
    final uri = Uri.parse('https://www.youtube.com/watch?v=${widget.videoId}');
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka tautan YouTube.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal membuka aplikasi atau tautan YouTube.'),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _playerSub?.cancel();
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(30),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Area Video 16:9
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _hasError || _controller == null
                ? _buildErrorState()
                : YoutubePlayer(
                    key: ValueKey('${widget.videoId}_$_retryCount'),
                    controller: _controller!,
                    aspectRatio: 16 / 9,
                  ),
          ),

          // Bar Bawah: Judul Video + Tombol Buka di YouTube
          Container(
            color: Colors.grey.shade900,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.play_circle_outline,
                  color: Colors.white70,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _openInYoutube,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent.shade100,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.open_in_new, size: 15),
                  label: const Text(
                    'YouTube',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Tampilan fallback dengan thumbnail YouTube asli jika embed dibatasi
  Widget _buildErrorState() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          _thumbnailUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(color: Colors.grey.shade900),
        ),
        Container(color: Colors.black.withAlpha(175)),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Video tidak dapat diputar langsung di aplikasi',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _openInYoutube,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('Tonton di YouTube'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _recreateController,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}