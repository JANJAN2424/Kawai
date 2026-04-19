import 'package:flutter/material.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kamai/services/reels_moderation_service.dart';
import 'package:kamai/services/video_caption_utils.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'video_player_screen.dart';

class VideoGalleryScreen extends StatefulWidget {
  const VideoGalleryScreen({super.key}); // ✅ Fixed

  @override
  State<VideoGalleryScreen> createState() => _VideoGalleryScreenState();
}

class _VideoGalleryScreenState extends State<VideoGalleryScreen> {
  List<_VideoItem> _videos = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadVideos();
  }

  Future<void> _loadVideos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'You must be logged in to view your videos.';
        });
        return;
      }

      // List all videos under Recorded/[uid]/
      final ref = FirebaseStorage.instance
          .ref()
          .child('Recorded')
          .child(user.uid);

      final result = await ref.listAll();

      final List<_VideoItem> items = [];
      for (final item in result.items) {
        final url = await item.getDownloadURL();
        final meta = await item.getMetadata();
        items.add(
          _VideoItem(
            name: VideoCaptionUtils.resolveCaption(
              fileName: item.name,
              metadata: meta,
            ),
            fileName: item.name,
            downloadUrl: url,
            size: meta.size ?? 0,
            updatedAt: meta.updated,
            ref: item,
          ),
        );
      }

      // Sort newest first
      items.sort(
        (a, b) =>
            (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)),
      );

      setState(() {
        _videos = items;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load videos: $e';
      });
    }
  }

  Future<void> _deleteVideo(_VideoItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: KawAIColors.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Delete Video',
          style: TextStyle(
            color: KawAIColors.deepTeal,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Delete "${item.name}"? This cannot be undone.',
          style: const TextStyle(color: KawAIColors.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: KawAIColors.deepTeal),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final user = FirebaseAuth.instance.currentUser;
      await item.ref.delete();
      if (user != null) {
        await ReelsModerationService.deleteReelRecord(
          ownerUid: user.uid,
          fileName: item.fileName,
        );
      }
      setState(() => _videos.remove(item));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${item.name}" deleted.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delete failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KawAIColors.mist,
      appBar: AppBar(
        title: const Text(
          'My Recorded Signs',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: KawAIColors.deepTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        actionsIconTheme: const IconThemeData(color: KawAIColors.softGold),
        actions: [
          IconButton(
            onPressed: _loadVideos,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [KawAIColors.mist, KawAIColors.cream],
          ),
        ),
        child: _isLoading
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: KawAIColors.deepTeal),
                    SizedBox(height: 16),
                    Text(
                      'Loading your signs...',
                      style: TextStyle(color: KawAIColors.mutedInk),
                    ),
                  ],
                ),
              )
            : _errorMessage != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: KawAIColors.deepTeal,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: KawAIColors.ink),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _loadVideos,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            : _videos.isEmpty
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.video_library_outlined,
                      color: KawAIColors.deepTeal,
                      size: 80,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'No recorded signs yet.',
                      style: TextStyle(
                        color: KawAIColors.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Record your first sign to see it here.',
                      style: TextStyle(color: KawAIColors.mutedInk),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: KawAIColors.softGold.withOpacity(0.75),
                      ),
                      boxShadow: KawAIShadows.soft,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: KawAIColors.mint,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.video_collection_rounded,
                            color: KawAIColors.deepTeal,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${_videos.length} sign${_videos.length == 1 ? '' : 's'} recorded',
                          style: const TextStyle(
                            color: KawAIColors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                      itemCount: _videos.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final video = _videos[index];
                        return _VideoCard(
                          video: video,
                          formatSize: _formatSize,
                          formatDate: _formatDate,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => VideoPlayerScreen(
                                  fileName: video.fileName,
                                  videoUrl: video.downloadUrl,
                                  videoName: video.name,
                                ),
                              ),
                            );
                          },
                          onDelete: () => _deleteVideo(video),
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// Data model
class _VideoItem {
  final String name;
  final String fileName;
  final String downloadUrl;
  final int size;
  final DateTime? updatedAt;
  final Reference ref;

  _VideoItem({
    required this.name,
    required this.fileName,
    required this.downloadUrl,
    required this.size,
    required this.updatedAt,
    required this.ref,
  });
}

// Card widget
class _VideoCard extends StatelessWidget {
  final _VideoItem video;
  final String Function(int) formatSize;
  final String Function(DateTime?) formatDate;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _VideoCard({
    required this.video,
    required this.formatSize,
    required this.formatDate,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.96),
      shadowColor: KawAIColors.deepTeal.withOpacity(0.12),
      elevation: 1.5,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Thumbnail placeholder
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: KawAIColors.mint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: KawAIColors.softGold.withOpacity(0.8),
                  ),
                ),
                child: const Icon(
                  Icons.play_circle_fill,
                  color: KawAIColors.deepTeal,
                  size: 38,
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.name,
                      style: const TextStyle(
                        color: KawAIColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.storage_rounded,
                          size: 13,
                          color: KawAIColors.mutedInk,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          formatSize(video.size),
                          style: const TextStyle(
                            color: KawAIColors.mutedInk,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 13,
                          color: KawAIColors.mutedInk,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          formatDate(video.updatedAt),
                          style: const TextStyle(
                            color: KawAIColors.mutedInk,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Actions
              Column(
                children: [
                  IconButton(
                    onPressed: onTap,
                    icon: const Icon(
                      Icons.play_arrow_rounded,
                      color: KawAIColors.deepTeal,
                      size: 28,
                    ),
                    tooltip: 'Play',
                  ),
                  IconButton(
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline,
                      color: Colors.red.shade300,
                      size: 22,
                    ),
                    tooltip: 'Delete',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
