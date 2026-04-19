import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kamai/services/reels_moderation_service.dart';
import 'package:kamai/services/video_caption_utils.dart';
import 'package:kamai/theme/kawai_theme.dart';

class VideoPlayerScreen extends StatefulWidget {
  final String fileName;
  final String videoUrl;
  final String videoName;

  const VideoPlayerScreen({
    super.key, // ✅ Fixed
    required this.fileName,
    required this.videoUrl,
    required this.videoName,
  });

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

  bool _isUploading = false;
  double _uploadProgress = 0.0;
  bool _uploadedToReels = false;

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

  Future<void> _waitForUiToSettle() {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });
    });
    return completer.future;
  }

  Future<File> _getCacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${dir.path}/video_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final cacheFileName = VideoCaptionUtils.buildCacheFileName(widget.fileName);
    return File('${cacheDir.path}/$cacheFileName');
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
        if (await cacheFile.exists()) {
          await cacheFile.delete();
        }
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> _initPlayer(File file) async {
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
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
    await _loadVideo();
  }

  Future<void> _uploadToReels() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must be logged in to upload.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KawAIColors.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Upload to Reels'),
        content: Text(
          'Share "${widget.videoName}" to KamAI Reels so others can see it? '
          'Public uploads may be limited later if safety checks flag them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: KawAIColors.deepTeal,
              foregroundColor: Colors.white,
            ),
            child: const Text('Upload'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    await _waitForUiToSettle();
    if (!mounted) {
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
    });

    try {
      final cacheFile = await _getCacheFile();
      if (!await cacheFile.exists()) {
        throw Exception('Video file not found. Please retry.');
      }

      final fileName = widget.fileName;

      // Upload to Recorded/[uid]/[filename].mp4
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('Recorded')
          .child(user.uid)
          .child(fileName);

      final uploadTask = storageRef.putFile(
        cacheFile,
        SettableMetadata(
          contentType: 'video/mp4',
          customMetadata: {
            VideoCaptionUtils.captionMetadataKey: widget.videoName,
          },
        ),
      );

      uploadTask.snapshotEvents.listen((snapshot) {
        if (mounted) {
          setState(() {
            _uploadProgress = snapshot.bytesTransferred / snapshot.totalBytes;
          });
        }
      });

      await uploadTask.whenComplete(() {});
      var moderationMetadataSynced = true;
      ReelModerationReviewResult? reviewResult;
      try {
        await ReelsModerationService.registerUploadedReel(
          ownerUid: user.uid,
          fileName: fileName,
          videoName: widget.videoName,
        );
        reviewResult = await ReelsModerationService.reviewUploadedVideo(
          file: cacheFile,
          ownerUid: user.uid,
          fileName: fileName,
          videoName: widget.videoName,
        );
      } catch (error) {
        moderationMetadataSynced = false;
        debugPrint('Reel moderation registration failed: $error');
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _isUploading = false;
        _uploadedToReels = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                moderationMetadataSynced
                    ? (reviewResult?.feedbackMessage ??
                          'Uploaded to KamAI Reels. Safety checks stay active.')
                    : 'Uploaded to KamAI Reels, but safety metadata is still missing.',
              ),
            ],
          ),
          backgroundColor: KawAIColors.jade,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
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
      backgroundColor: KawAIColors.mist,
      appBar: AppBar(
        backgroundColor: KawAIColors.deepTeal,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.videoName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (_playingFromCache)
              const Row(
                children: [
                  Icon(Icons.offline_bolt, color: Colors.white70, size: 11),
                  SizedBox(width: 3),
                  Text(
                    'Playing offline',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
          ],
        ),
        actions: [
          if (_isReady)
            GestureDetector(
              onTap: () => setState(() => _mirrored = !_mirrored),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _mirrored
                      ? KawAIColors.softGold.withOpacity(0.24)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white38),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.flip, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'Mirror',
                      style: TextStyle(color: Colors.white, fontSize: 11),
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
      bottomNavigationBar: _isReady
          ? Container(
              decoration: BoxDecoration(
                color: KawAIColors.cream,
                boxShadow: [
                  BoxShadow(
                    color: KawAIColors.deepTeal.withOpacity(0.12),
                    blurRadius: 20,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 12,
                bottom: MediaQuery.of(context).padding.bottom + 12,
              ),
              child: _isUploading
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.cloud_upload,
                              color: KawAIColors.jade,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Uploading... ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(
                                color: KawAIColors.deepTeal,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: _uploadProgress,
                            minHeight: 6,
                            backgroundColor: KawAIColors.mint,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              KawAIColors.jade,
                            ),
                          ),
                        ),
                      ],
                    )
                  : SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _uploadedToReels ? null : _uploadToReels,
                        icon: Icon(
                          _uploadedToReels
                              ? Icons.check_circle
                              : Icons.cloud_upload_outlined,
                          size: 20,
                        ),
                        label: Text(
                          _uploadedToReels
                              ? 'Uploaded to Reels'
                              : 'Upload to Reels',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _uploadedToReels
                              ? KawAIColors.mutedInk
                              : KawAIColors.deepTeal,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
            )
          : null,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: KawAIGradients.appBackground),
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isDownloading) {
      return Center(
        child: _buildStateCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.download_rounded,
                  color: KawAIColors.jade,
                  size: 56,
                ),
                const SizedBox(height: 24),
                Text(
                  widget.videoName,
                  style: const TextStyle(
                    color: KawAIColors.deepTeal,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Saving for offline playback...',
                  style: TextStyle(color: KawAIColors.mutedInk, fontSize: 13),
                ),
                const SizedBox(height: 24),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _downloadProgress > 0 ? _downloadProgress : null,
                    minHeight: 10,
                    backgroundColor: KawAIColors.mint,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      KawAIColors.jade,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _downloadProgress > 0
                      ? '${(_downloadProgress * 100).toStringAsFixed(0)}%'
                      : 'Connecting...',
                  style: const TextStyle(
                    color: KawAIColors.mutedInk,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_hasError) {
      return Center(
        child: _buildStateCard(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_off, color: Colors.red, size: 64),
                const SizedBox(height: 16),
                const Text(
                  'Could not play this video.',
                  style: TextStyle(
                    color: KawAIColors.deepTeal,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage,
                  style: const TextStyle(
                    color: KawAIColors.mutedInk,
                    fontSize: 11,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _loadVideo,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KawAIColors.deepTeal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_isReady && _videoController != null) {
      return Center(
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()..scale(_mirrored ? -1.0 : 1.0, 1.0),
          child: Video(
            controller: _videoController!,
            controls: AdaptiveVideoControls,
          ),
        ),
      );
    }

    return const Center(
      child: CircularProgressIndicator(color: KawAIColors.deepTeal),
    );
  }

  Widget _buildStateCard({required Widget child}) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 460),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.88),
        borderRadius: BorderRadius.circular(28),
        boxShadow: KawAIShadows.glass,
      ),
      child: child,
    );
  }
}
