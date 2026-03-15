import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:kamai/customlibrary/custom_library.dart';

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final PageController _pageController = PageController();
  List<_ReelItem> _reels = [];
  bool _isLoading = true;
  int _currentIndex = 0;
  final Map<String, String> _userNameCache = {};

  @override
  void initState() {
    super.initState();
    _loadReels();
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (final r in _reels) {
      r.player.dispose();
    }
    super.dispose();
  }

  Future<String> _getUserName(String uid) async {
    if (_userNameCache.containsKey(uid)) return _userNameCache[uid]!;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final name = doc.data()?['username'] ??
          doc.data()?['name'] ??
          uid.substring(0, uid.length.clamp(0, 8));
      _userNameCache[uid] = name;
      return name;
    } catch (_) {
      return uid.substring(0, uid.length.clamp(0, 8));
    }
  }

  String _loadError = '';

  Future<void> _loadReels() async {
    setState(() {
      _loadError = '';
      _isLoading = true;
    });
    try {
      final ref = FirebaseStorage.instance.ref().child('Recorded');
      final result = await ref.listAll();
      debugPrint('Reels: found ${result.prefixes.length} user folders');

      final List<_ReelItem> items = [];

      for (final folder in result.prefixes) {
        final uid = folder.name;
        debugPrint('Reels: loading folder $uid');
        final username = await _getUserName(uid);
        final videos = await folder.listAll();
        debugPrint('Reels: ${videos.items.length} videos in $uid');

        for (final video in videos.items) {
          try {
            final url = await video.getDownloadURL();
            final meta = await video.getMetadata();
            items.add(_ReelItem(
              uid: uid,
              username: username,
              fileName: video.name,
              videoName: video.name
                  .replaceAll('.mp4', '')
                  .replaceAll('_', ' '),
              downloadUrl: url,
              updatedAt: meta.updated,
            ));
            debugPrint('Reels: added ${video.name}');
          } catch (e) {
            debugPrint('Reels: error loading ${video.name}: $e');
          }
        }
      }

      items.sort((a, b) =>
          (b.updatedAt ?? DateTime(0))
              .compareTo(a.updatedAt ?? DateTime(0)));

      debugPrint('Reels: total ${items.length} videos loaded');

      if (mounted) {
        setState(() {
          _reels = items;
          _isLoading = false;
          _loadError = items.isEmpty
              ? 'Found ${result.prefixes.length} folders but 0 videos loaded'
              : '';
        });
        if (items.isNotEmpty) _initReel(0);
      }
    } catch (e) {
      debugPrint('Load reels FATAL error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = e.toString();
        });
      }
    }
  }

  Future<void> _initReel(int index) async {
    if (index < 0 || index >= _reels.length) return;
    final reel = _reels[index];
    if (reel.isInitialized) {
      await reel.player.play();
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory('${dir.path}/reels_cache');
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }
      final safeName = reel.fileName.replaceAll(RegExp(r'[^\w.-]'), '_');
      final localFile = File('${cacheDir.path}/$safeName');

      if (!await localFile.exists()) {
        final client = http.Client();
        final request = http.Request('GET', Uri.parse(reel.downloadUrl));
        final response = await client.send(request);
        final sink = localFile.openWrite();
        await for (final chunk in response.stream) {
          sink.add(chunk);
        }
        await sink.flush();
        await sink.close();
        client.close();
      }

      await reel.player.open(Media(localFile.path), play: true);
      reel.isInitialized = true;
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Init reel $index error: $e');
    }
  }

  void _onPageChanged(int index) {
    if (_currentIndex < _reels.length) {
      _reels[_currentIndex].player.pause();
    }
    setState(() => _currentIndex = index);
    _initReel(index);
    if (index + 1 < _reels.length) _initReel(index + 1);
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length.clamp(0, 2)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,

      // ── Solid green AppBar ─────────────────────────────────────
      appBar: AppBar(
        backgroundColor: const Color(0xFF00782B),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        title: const Text(
          'KamAI Reels',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _reels = [];
                _isLoading = true;
                _currentIndex = 0;
              });
              _loadReels();
            },
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh',
          ),
        ],
      ),

      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF00782B)),
            )
          : _reels.isEmpty
              ? _emptyState()
              : Stack(
                  children: [
                    // ── Full-screen vertical reel pager ────────
                    PageView.builder(
                      controller: _pageController,
                      scrollDirection: Axis.vertical,
                      itemCount: _reels.length,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, index) => _ReelCard(
                        reel: _reels[index],
                        isActive: index == _currentIndex,
                        getInitials: _getInitials,
                        isOwn: _reels[index].uid ==
                            FirebaseAuth.instance.currentUser?.uid,
                        onLike: () => setState(
                          () => _reels[index].isLiked =
                              !_reels[index].isLiked,
                        ),
                      ),
                    ),

                    // ── + FAB bottom center → opens CustomLibraryScreen ─
                    Positioned(
                      bottom: MediaQuery.of(context).padding.bottom + 20,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CustomLibraryScreen(),
                            ),
                          ),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.add,
                              color: Color(0xFF00782B),
                              size: 30,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  // ── Empty state ──────────────────────────────────────────────────
  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.video_library_outlined,
                color: Colors.white24, size: 80),
            const SizedBox(height: 16),
            const Text(
              'No reels yet.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Record your first sign to see it here.',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
            // Show error if any
            if (_loadError.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withOpacity(0.4)),
                ),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red, size: 16),
                        SizedBox(width: 6),
                        Text('Error loading reels:',
                            style: TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _loadError,
                      style: const TextStyle(
                          color: Colors.white54, fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CustomLibraryScreen(),
                ),
              ),
              icon: const Icon(Icons.videocam, size: 18),
              label: const Text('Record a Sign'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00782B),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Reel data model ──────────────────────────────────────────────────────────

class _ReelItem {
  final String uid;
  final String username;
  final String fileName;
  final String videoName;
  final String downloadUrl;
  final DateTime? updatedAt;
  bool isInitialized = false;
  bool isLiked = false;
  final Player player = Player();
  late final VideoController videoController;

  _ReelItem({
    required this.uid,
    required this.username,
    required this.fileName,
    required this.videoName,
    required this.downloadUrl,
    required this.updatedAt,
  }) {
    videoController = VideoController(player);
    player.setPlaylistMode(PlaylistMode.single);
  }
}

// ─── Single reel card ─────────────────────────────────────────────────────────

class _ReelCard extends StatefulWidget {
  final _ReelItem reel;
  final bool isActive;
  final bool isOwn;
  final String Function(String) getInitials;
  final VoidCallback onLike;

  const _ReelCard({
    required this.reel,
    required this.isActive,
    required this.isOwn,
    required this.getInitials,
    required this.onLike,
  });

  @override
  State<_ReelCard> createState() => _ReelCardState();
}

class _ReelCardState extends State<_ReelCard> {
  bool _showHeart = false;

  void _onDoubleTap() {
    if (!widget.reel.isLiked) widget.onLike();
    setState(() => _showHeart = true);
    Future.delayed(
      const Duration(milliseconds: 700),
      () => mounted ? setState(() => _showHeart = false) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: _onDoubleTap,
      onTap: () => widget.reel.player.state.playing
          ? widget.reel.player.pause()
          : widget.reel.player.play(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Black background ──────────────────────────────────
          Container(color: Colors.black),

          // ── Video player ──────────────────────────────────────
          Video(
            controller: widget.reel.videoController,
            controls: NoVideoControls,
            fit: BoxFit.cover,
          ),

          // ── Loading spinner ───────────────────────────────────
          if (!widget.reel.isInitialized)
            const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF00782B),
                strokeWidth: 2,
              ),
            ),

          // ── Bottom gradient ───────────────────────────────────
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Color(0x44000000),
                    Color(0xBB000000),
                  ],
                  stops: [0.0, 0.5, 0.75, 1.0],
                ),
              ),
            ),
          ),

          // ── Double-tap heart ──────────────────────────────────
          if (_showHeart)
            Center(
              child: AnimatedOpacity(
                opacity: _showHeart ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 250),
                child: const Icon(
                  Icons.favorite,
                  color: Colors.white,
                  size: 80,
                ),
              ),
            ),

          // ── Bottom-left: avatar + username + caption ──────────
          Positioned(
            left: 12,
            bottom: 90,
            right: 72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    // Avatar circle with initials
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF00782B),
                        shape: BoxShape.circle,
                        border:
                            Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          widget.getInitials(widget.reel.username),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        widget.reel.username,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Caption
                Text(
                  widget.reel.videoName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // ── Right-side action buttons ─────────────────────────
          Positioned(
            right: 12,
            bottom: 100,
            child: Column(
              children: [
                // Like
                GestureDetector(
                  onTap: widget.onLike,
                  child: Icon(
                    widget.reel.isLiked
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: widget.reel.isLiked ? Colors.red : Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 28),

                // Comment
                GestureDetector(
                  onTap: () {},
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 28),

                // Share (mirrored reply icon)
                GestureDetector(
                  onTap: () {},
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..scale(-1.0, 1.0),
                    child: const Icon(
                      Icons.reply_rounded,
                      color: Colors.white,
                      size: 28,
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
}