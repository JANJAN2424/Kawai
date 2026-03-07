import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;

class VideoPlayerScreen extends StatefulWidget {
  final String videoUrl;
  final String videoName;

  const VideoPlayerScreen({
    Key? key,
    required this.videoUrl,
    required this.videoName,
  }) : super(key: key);

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  Player? _player;
  VideoController? _videoController;

  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  bool _isReady = false;
  bool _hasError = false;
  String _errorMessage = '';
  bool _playingFromCache = false;
  bool _mirrored = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _loadVideo();
  }

  Future<File> _getCacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${dir.path}/video_cache');
    if (!await cacheDir.exists()) await cacheDir.create(recursive: true);
    final safeName = widget.videoName
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .replaceAll(' ', '_');
    return File('${cacheDir.path}/$safeName.mp4');
  }

  Future<void> _loadVideo() async {
    setState(() {
      _isDownloading = false;
      _downloadProgress = 0.0;
      _hasError = false;
      _isReady = false;
      _playingFromCache = false;
    });

    await _player?.dispose();
    _player = null;
    _videoController = null;

    try {
      final cacheFile = await _getCacheFile();
      if (await cacheFile.exists()) {
        setState(() => _playingFromCache = true);
        await _initPlayer(cacheFile);
      } else {
        await _downloadAndCache(cacheFile);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _hasError = true;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _downloadAndCache(File cacheFile) async {
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
    });

    try {
      final client = http.Client();
      final request = http.Request('GET', Uri.parse(widget.videoUrl));
      final response = await client.send(request);
      final totalBytes = response.contentLength ?? 0;
      int receivedBytes = 0;

      final sink = cacheFile.openWrite();
      await for (final chunk in response.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0 && mounted) {
          setState(() => _downloadProgress = receivedBytes / totalBytes);
        }
      }
      await sink.flush();
      await sink.close();
      client.close();

      if (mounted) {
        setState(() => _isDownloading = false);
        await _initPlayer(cacheFile);
      }
    } catch (e) {
      try {
        if (await cacheFile.exists()) await cacheFile.delete();
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> _initPlayer(File file) async {
    // media_kit uses libmpv/FFmpeg under the hood — handles H.264 High Profile
    // (avc1.640029) via software decoding, bypassing ExoPlayer entirely
    final player = Player();
    final videoController = VideoController(player);

    await player.open(Media(file.path), play: true);

    if (mounted) {
      setState(() {
        _player = player;
        _videoController = videoController;
        _isReady = true;
      });
    } else {
      await player.dispose();
    }
  }

  Future<void> _redownload() async {
    try {
      final f = await _getCacheFile();
      if (await f.exists()) await f.delete();
    } catch (_) {}
    await _loadVideo();
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xFF00782B),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.videoName,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            if (_playingFromCache)
              const Row(
                children: [
                  Icon(Icons.offline_bolt, color: Colors.white70, size: 11),
                  SizedBox(width: 3),
                  Text('Playing offline',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 11)),
                ],
              ),
          ],
        ),
        actions: [
          // Mirror toggle
          if (_isReady)
            GestureDetector(
              onTap: () => setState(() => _mirrored = !_mirrored),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _mirrored
                      ? Colors.white24
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white38),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.flip, color: Colors.white, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      _mirrored ? 'Mirrored' : 'Mirror',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          if (_isReady)
            IconButton(
              onPressed: _redownload,
              icon: const Icon(Icons.refresh),
              tooltip: 'Re-download',
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    // ── Downloading ──────────────────────────────────────────
    if (_isDownloading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.download_rounded,
                  color: Color(0xFF00782B), size: 56),
              const SizedBox(height: 24),
              Text(
                widget.videoName,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              const Text('Saving for offline playback…',
                  style:
                      TextStyle(color: Colors.white38, fontSize: 13)),
              const SizedBox(height: 24),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value:
                      _downloadProgress > 0 ? _downloadProgress : null,
                  minHeight: 10,
                  backgroundColor: Colors.white12,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF00782B)),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _downloadProgress > 0
                    ? '${(_downloadProgress * 100).toStringAsFixed(0)}%'
                    : 'Connecting…',
                style: const TextStyle(
                    color: Colors.white54, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    // ── Error ────────────────────────────────────────────────
    if (_hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.videocam_off,
                  color: Colors.red, size: 64),
              const SizedBox(height: 16),
              const Text('Could not play this video.',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(_errorMessage,
                  style: const TextStyle(
                      color: Colors.white38, fontSize: 11),
                  textAlign: TextAlign.center,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadVideo,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00782B),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 28, vertical: 14),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // ── Player ───────────────────────────────────────────────
    if (_isReady && _videoController != null) {
      return Center(
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..scale(_mirrored ? -1.0 : 1.0, 1.0),
          child: Video(
            controller: _videoController!,
            controls: AdaptiveVideoControls,
          ),
        ),
      );
    }

    return const Center(
      child: CircularProgressIndicator(color: Color(0xFF00782B)),
    );
  }
}