import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Kartu pemutar video YouTube panduan pengolahan sampah.
/// Mendukung embed 16:9, tombol Buka di YouTube, penanganan error,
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
  late YoutubePlayerController _controller;
  StreamSubscription<YoutubePlayerValue>? _playerSub;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initController();
  }

  void _initController() {
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: false,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        mute: false,
        enableCaption: true,
        captionLanguage: 'id',
      ),
    );

    _playerSub = _controller.listen((value) {
      if (value.hasError && !_hasError && mounted) {
        setState(() {
          _hasError = true;
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant GuidanceVideoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      setState(() {
        _hasError = false;
      });
      _controller.loadVideoById(videoId: widget.videoId);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller.pauseVideo();
    }
  }

  Future<void> _retryLoad() async {
    await _playerSub?.cancel();
    await _controller.close();
    if (!mounted) return;
    setState(() {
      _hasError = false;
    });
    _initController();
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
    _controller.close();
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
            child: _hasError
                ? _buildErrorState()
                : YoutubePlayer(
                    controller: _controller,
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

  Widget _buildErrorState() {
    return Container(
      color: Colors.grey.shade900,
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.orangeAccent,
              size: 36,
            ),
            const SizedBox(height: 8),
            const Text(
              'Gagal memuat video panduan',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _retryLoad,
                  icon: const Icon(Icons.refresh, size: 16, color: Colors.white),
                  label: const Text(
                    'Coba Lagi',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                TextButton.icon(
                  onPressed: _openInYoutube,
                  icon: Icon(
                    Icons.open_in_new,
                    size: 16,
                    color: Colors.redAccent.shade100,
                  ),
                  label: Text(
                    'Buka di YouTube',
                    style: TextStyle(color: Colors.redAccent.shade100),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}