import 'package:flutter/material.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'video_player_screen.dart';

class VideoGalleryScreen extends StatefulWidget {
  const VideoGalleryScreen({Key? key}) : super(key: key);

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

      // List all videos under Recorded/<uid>/
      final ref = FirebaseStorage.instance
          .ref()
          .child('Recorded')
          .child(user.uid);

      final result = await ref.listAll();

      final List<_VideoItem> items = [];
      for (final item in result.items) {
        final url = await item.getDownloadURL();
        final meta = await item.getMetadata();
        items.add(_VideoItem(
          name: item.name.replaceAll('.mp4', '').replaceAll('_', ' '),
          fileName: item.name,
          downloadUrl: url,
          size: meta.size ?? 0,
          updatedAt: meta.updated,
          ref: item,
        ));
      }

      // Sort newest first
      items.sort((a, b) => (b.updatedAt ?? DateTime(0))
          .compareTo(a.updatedAt ?? DateTime(0)));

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
      builder: (_) => AlertDialog(
        title: const Text('Delete Video'),
        content: Text('Delete "${item.name}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await item.ref.delete();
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
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: const Text(
          'My Recorded Signs',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF00782B),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _loadVideos,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFF00782B)),
                  SizedBox(height: 16),
                  Text('Loading your signs...',
                      style: TextStyle(color: Colors.white54)),
                ],
              ),
            )
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          color: Colors.red, size: 48),
                      const SizedBox(height: 12),
                      Text(_errorMessage!,
                          style: const TextStyle(color: Colors.white70),
                          textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _loadVideos,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00782B)),
                      ),
                    ],
                  ),
                )
              : _videos.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.video_library_outlined,
                              color: Colors.white24, size: 80),
                          const SizedBox(height: 16),
                          const Text(
                            'No recorded signs yet.',
                            style: TextStyle(
                                color: Colors.white54,
                                fontSize: 18,
                                fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Record your first sign to see it here.',
                            style: TextStyle(color: Colors.white38),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        // Header count
                        Container(
                          color: const Color(0xFF1E1E1E),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          child: Row(
                            children: [
                              const Icon(Icons.video_collection,
                                  color: Color(0xFF00782B), size: 18),
                              const SizedBox(width: 8),
                              Text(
                                '${_videos.length} sign${_videos.length == 1 ? '' : 's'} recorded',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _videos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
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
    );
  }
}

// ─── Data model ─────────────────────────────────────────────────────────────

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

// ─── Card widget ─────────────────────────────────────────────────────────────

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
      color: const Color(0xFF1E1E1E),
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
                  color: const Color(0xFF00782B).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFF00782B).withOpacity(0.4)),
                ),
                child: const Icon(
                  Icons.play_circle_fill,
                  color: Color(0xFF00782B),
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
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.storage,
                            size: 13, color: Colors.white38),
                        const SizedBox(width: 4),
                        Text(
                          formatSize(video.size),
                          style: const TextStyle(
                              color: Colors.white38, fontSize: 12),
                        ),
                        const SizedBox(width: 12),
                        Icon(Icons.calendar_today,
                            size: 13, color: Colors.white38),
                        const SizedBox(width: 4),
                        Text(
                          formatDate(video.updatedAt),
                          style: const TextStyle(
                              color: Colors.white38, fontSize: 12),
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
                    icon: const Icon(Icons.play_arrow,
                        color: Color(0xFF00782B), size: 28),
                    tooltip: 'Play',
                  ),
                  IconButton(
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline,
                        color: Colors.red.shade300, size: 22),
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