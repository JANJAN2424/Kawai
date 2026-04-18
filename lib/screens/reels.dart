import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:kamai/customlibrary/custom_library.dart';
import 'package:kamai/screens/reels_notifications_page.dart';
import 'package:kamai/screens/reels_profile_page.dart';
import 'package:kamai/services/admin_content_service.dart';
import 'package:kamai/services/reels_moderation_service.dart';
import 'package:kamai/services/video_caption_utils.dart';
import 'package:kamai/theme/kawai_theme.dart';

// ─── Cache Manager ────────────────────────────────────────────────────────────
class _ReelsCacheManager {
  static const int kMaxCacheBytes = 300 * 1024 * 1024;
  static const int kMaxAgeDays = 7;
  static const String kCacheDirName = 'reels_cache';
  static const String kManifestName = 'manifest.json';

  late Directory _cacheDir;
  late File _manifestFile;
  Map<String, Map<String, dynamic>> _manifest = {};
  bool _initialized = false;
  final Set<String> _downloading = {};

  Future<void> init() async {
    if (_initialized) return;
    final docs = await getApplicationDocumentsDirectory();
    _cacheDir = Directory('${docs.path}/$kCacheDirName');
    if (!await _cacheDir.exists()) await _cacheDir.create(recursive: true);
    _manifestFile = File('${_cacheDir.path}/$kManifestName');
    await _loadManifest();
    await _evictExpired();
    _initialized = true;
  }

  File? getCachedFile(String fileName) {
    final safe = _safeName(fileName);
    if (_manifest[safe] == null) return null;
    final file = File('${_cacheDir.path}/$safe');
    if (!file.existsSync()) {
      _manifest.remove(safe);
      return null;
    }
    _touchEntry(safe);
    _saveManifest();
    return file;
  }

  void downloadInBackground(String fileName, String url) {
    final safe = _safeName(fileName);
    if (_manifest.containsKey(safe)) return;
    if (_downloading.contains(safe)) return;
    _downloading.add(safe);
    _doDownload(safe, url)
        .catchError((e) => debugPrint('BG download failed [$fileName]: $e'))
        .whenComplete(() => _downloading.remove(safe));
  }

  Future<void> _doDownload(String safe, String url) async {
    await init();
    await _evictToFit();
    final dest = File('${_cacheDir.path}/$safe');
    final client = http.Client();
    try {
      final response = await client.send(http.Request('GET', Uri.parse(url)));
      final sink = dest.openWrite();
      int bytes = 0;
      await for (final chunk in response.stream) {
        sink.add(chunk);
        bytes += chunk.length;
      }
      await sink.flush();
      await sink.close();
      _manifest[safe] = {
        'lastAccessed': DateTime.now().toIso8601String(),
        'sizeBytes': bytes,
      };
      await _saveManifest();
    } catch (e) {
      if (await dest.exists()) await dest.delete();
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<void> clearAll() async {
    await init();
    await for (final entity in _cacheDir.list()) {
      if (entity is File && entity.path != _manifestFile.path) {
        await entity.delete();
      }
    }
    _manifest.clear();
    await _saveManifest();
  }

  int get totalCacheBytes =>
      _manifest.values.fold(0, (s, e) => s + ((e['sizeBytes'] as int?) ?? 0));

  String _safeName(String n) => n.replaceAll(RegExp(r'[^\w.-]'), '_');
  void _touchEntry(String s) =>
      _manifest[s]?['lastAccessed'] = DateTime.now().toIso8601String();

  Future<void> _loadManifest() async {
    if (!await _manifestFile.exists()) {
      _manifest = {};
      return;
    }
    try {
      final decoded =
          jsonDecode(await _manifestFile.readAsString())
              as Map<String, dynamic>;
      _manifest = decoded.map(
        (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
      );
    } catch (_) {
      _manifest = {};
    }
  }

  Future<void> _saveManifest() async {
    try {
      await _manifestFile.writeAsString(jsonEncode(_manifest));
    } catch (e) {
      debugPrint('Manifest save failed: $e');
    }
  }

  Future<void> _evictExpired() async {
    final cutoff = DateTime.now().subtract(const Duration(days: kMaxAgeDays));
    final remove = <String>[];
    for (final e in _manifest.entries) {
      final ts = DateTime.tryParse((e.value['lastAccessed'] as String?) ?? '');
      if (ts == null || ts.isBefore(cutoff)) remove.add(e.key);
    }
    for (final k in remove) {
      final f = File('${_cacheDir.path}/$k');
      if (await f.exists()) await f.delete();
      _manifest.remove(k);
    }
    if (remove.isNotEmpty) await _saveManifest();
  }

  Future<void> _evictToFit() async {
    if (totalCacheBytes < kMaxCacheBytes) return;
    final sorted = _manifest.entries.toList()
      ..sort((a, b) {
        final ta =
            DateTime.tryParse((a.value['lastAccessed'] as String?) ?? '') ??
            DateTime(0);
        final tb =
            DateTime.tryParse((b.value['lastAccessed'] as String?) ?? '') ??
            DateTime(0);
        return ta.compareTo(tb);
      });
    for (final e in sorted) {
      if (totalCacheBytes < kMaxCacheBytes) break;
      final f = File('${_cacheDir.path}/${e.key}');
      if (await f.exists()) await f.delete();
      _manifest.remove(e.key);
    }
    await _saveManifest();
  }

  String fmtBytes(int b) {
    if (b < 1024) return '${b}B';
    if (b < 1048576) return '${(b / 1024).toStringAsFixed(1)}KB';
    return '${(b / 1048576).toStringAsFixed(1)}MB';
  }
}

final _reelsCacheManager = _ReelsCacheManager();

enum _ReelsFeedTab { forYou, following }

enum _ReelAction { delete, report }

// ─── ReelsPage ────────────────────────────────────────────────────────────────

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  List<_ReelItem> _allReels = [];
  List<_ReelItem> _reels = [];
  Set<String> _followingUserIds = <String>{};
  bool _isLoading = true;
  bool _isSwitchingFeed = false;
  bool _isRouteVisible = true;
  int _currentIndex = 0;
  int _playRequestToken = 0;
  final Map<String, ReelsUserProfileData> _userProfileCache = {};
  ReelsUserProfileData? _currentUserProfile;
  Stream<int>? _unreadNotificationCountStream;
  String _loadError = '';
  _ReelsFeedTab _activeFeedTab = _ReelsFeedTab.forYou;

  // ── BLASTBufferQueue fix ───────────────────────────────────────────────────
  // Keep at most (_keepAliveRadius * 2 + 1) = 3 players alive simultaneously.
  // Players outside this window are fully disposed, releasing their
  // SurfaceView buffer slots. This prevents "Already acquired max frames 6".
  static const int _keepAliveRadius = 1;

  bool get _isFollowingFeed => _activeFeedTab == _ReelsFeedTab.following;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId != null) {
      _unreadNotificationCountStream =
          ReelsSocialService.unreadNotificationCountStream(
            userId: currentUserId,
          );
      unawaited(_loadCurrentUserProfile());
    }
    _reelsCacheManager.init().then((_) => _loadReels());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    for (final r in _reels) {
      r.disposePlayer();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (_isRouteVisible) {
          unawaited(_resumeFeedPlayback());
        }
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _suspendFeedPlayback();
        break;
    }
  }

  void _suspendFeedPlayback() {
    _playRequestToken++;
    _disposeReelPlayers(_allReels);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _resumeFeedPlayback() async {
    if (!mounted || !_isRouteVisible || _isLoading || _reels.isEmpty) {
      return;
    }

    final resumeIndex = _currentIndex < _reels.length
        ? _currentIndex
        : _reels.length - 1;
    _syncPlayersAround(resumeIndex);
    if (!mounted) {
      return;
    }

    setState(() => _currentIndex = resumeIndex);
    await _activateReel(resumeIndex);
    if (mounted && _isRouteVisible) {
      _primeAround(resumeIndex);
    }
  }

  Future<T?> _presentFromReels<T>(
    Future<T?> Function() openView, {
    Future<void> Function(T? result)? onReturn,
  }) async {
    _isRouteVisible = false;
    _suspendFeedPlayback();

    T? result;
    try {
      result = await openView();
    } finally {
      if (mounted) {
        _isRouteVisible = true;
        if (onReturn != null) {
          await onReturn(result);
        }
        if (mounted) {
          await _resumeFeedPlayback();
        }
      }
    }

    return result;
  }

  Future<ReelsUserProfileData> _getUserProfile(String uid) async {
    final cached = _userProfileCache[uid];
    if (cached != null) {
      return cached;
    }

    final profile = await ReelsSocialService.loadUserProfile(uid: uid);
    _userProfileCache[uid] = profile;
    return profile;
  }

  Future<void> _loadCurrentUserProfile({bool forceRefresh = false}) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      if (mounted && _currentUserProfile != null) {
        setState(() => _currentUserProfile = null);
      }
      return;
    }

    if (!forceRefresh) {
      final cached = _userProfileCache[currentUser.uid];
      if (cached != null) {
        if (mounted) {
          setState(() => _currentUserProfile = cached);
        }
        return;
      }
    }

    final emailPrefix =
        currentUser.email != null && currentUser.email!.isNotEmpty
        ? currentUser.email!.split('@').first.trim()
        : null;
    final profile = await ReelsSocialService.loadUserProfile(
      uid: currentUser.uid,
      fallbackDisplayName: currentUser.displayName,
      fallbackUsername: emailPrefix,
      fallbackProfileImageUrl: currentUser.photoURL,
    );
    _userProfileCache[currentUser.uid] = profile;

    if (!mounted) {
      return;
    }

    setState(() => _currentUserProfile = profile);
  }

  Future<Set<String>> _loadFollowingUserIds() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      return <String>{};
    }

    return ReelsSocialService.loadFollowingUserIds(
      currentUserId: currentUserId,
    );
  }

  List<_ReelItem> _filteredReelsForTab(
    _ReelsFeedTab tab, {
    Set<String>? followingUserIds,
  }) {
    if (tab == _ReelsFeedTab.forYou) {
      return List<_ReelItem>.from(_allReels);
    }

    final allowedIds = followingUserIds ?? _followingUserIds;
    return _allReels
        .where((reel) => allowedIds.contains(reel.uid))
        .toList(growable: false);
  }

  void _disposeReelPlayers(Iterable<_ReelItem> reels) {
    final seen = <_ReelItem>{};
    for (final reel in reels) {
      if (seen.add(reel)) {
        reel.disposePlayer();
      }
    }
  }

  void _resetFeedViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_pageController.hasClients) {
        return;
      }

      _pageController.jumpToPage(0);
    });
  }

  Future<void> _applyFeedSelection({
    required _ReelsFeedTab tab,
    Set<String>? followingUserIds,
  }) async {
    _playRequestToken++;
    _disposeReelPlayers(_allReels);

    final resolvedFollowingIds = followingUserIds ?? _followingUserIds;
    final filtered = _filteredReelsForTab(
      tab,
      followingUserIds: resolvedFollowingIds,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _activeFeedTab = tab;
      _followingUserIds = resolvedFollowingIds;
      _reels = filtered;
      _currentIndex = 0;
    });

    _resetFeedViewport();

    if (_isRouteVisible && filtered.isNotEmpty) {
      _syncPlayersAround(0);
      unawaited(_activateReel(0));
      _primeAround(0);
    }
  }

  Future<void> _switchFeedTab(_ReelsFeedTab tab) async {
    if (_isSwitchingFeed || (_activeFeedTab == tab && !_isLoading)) {
      return;
    }

    setState(() => _isSwitchingFeed = true);

    try {
      Set<String>? followingUserIds;
      if (tab == _ReelsFeedTab.following) {
        followingUserIds = await _loadFollowingUserIds();
      }

      if (!mounted) {
        return;
      }

      await _applyFeedSelection(tab: tab, followingUserIds: followingUserIds);
    } finally {
      if (mounted) {
        setState(() => _isSwitchingFeed = false);
      }
    }
  }

  Future<void> _refreshFollowingFeedIfNeeded() async {
    if (!_isFollowingFeed) {
      return;
    }

    final followingUserIds = await _loadFollowingUserIds();
    if (!mounted) {
      return;
    }

    await _applyFeedSelection(
      tab: _ReelsFeedTab.following,
      followingUserIds: followingUserIds,
    );
  }

  void _showSnackBar(
    String message, {
    Color backgroundColor = const Color(0xFF00782B),
  }) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: backgroundColor),
    );
  }

  Future<void> _toggleLike(int index) async {
    if (index < 0 || index >= _reels.length) {
      return;
    }

    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      _showSnackBar(
        'You must be logged in to like reels.',
        backgroundColor: Colors.red,
      );
      return;
    }

    final reel = _reels[index];
    if (reel.isLikeBusy) {
      return;
    }

    setState(() => reel.isLikeBusy = true);
    try {
      final socialState = await ReelsSocialService.toggleLike(
        ownerUid: reel.uid,
        fileName: reel.fileName,
        currentUserId: currentUserId,
        videoName: reel.videoName,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        reel.isLiked = socialState.isLiked;
        reel.likeCount = socialState.likeCount;
      });
    } catch (e) {
      _showSnackBar(
        'Unable to update likes right now.',
        backgroundColor: Colors.red,
      );
    } finally {
      if (mounted) {
        setState(() => reel.isLikeBusy = false);
      }
    }
  }

  Future<void> _openProfile(_ReelItem reel) async {
    await _presentFromReels<void>(
      () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReelsProfilePage(
            userId: reel.uid,
            initialDisplayName: reel.displayName,
            initialUsername: reel.username,
            initialProfileImageUrl: reel.profileImageUrl,
            initialRoleLabel: reel.roleLabel,
          ),
        ),
      ),
      onReturn: (_) => _refreshFollowingFeedIfNeeded(),
    );
  }

  Future<void> _openNotifications() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      _showSnackBar(
        'You must be logged in to view notifications.',
        backgroundColor: Colors.red,
      );
      return;
    }

    await _presentFromReels<void>(
      () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReelsNotificationsPage(userId: currentUserId),
        ),
      ),
    );
  }

  Future<void> _openOwnProfile() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _showSnackBar(
        'You must be logged in to view your profile.',
        backgroundColor: Colors.red,
      );
      return;
    }

    final profile = _currentUserProfile;
    final emailPrefix =
        currentUser.email != null && currentUser.email!.isNotEmpty
        ? currentUser.email!.split('@').first.trim()
        : null;
    await _presentFromReels<void>(
      () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReelsProfilePage(
            userId: currentUser.uid,
            initialDisplayName: profile?.displayName ?? currentUser.displayName,
            initialUsername: profile?.username ?? emailPrefix,
            initialProfileImageUrl:
                profile?.profileImageUrl ?? currentUser.photoURL,
            initialRoleLabel: profile?.roleLabel,
          ),
        ),
      ),
      onReturn: (_) async {
        await _loadCurrentUserProfile(forceRefresh: true);
        await _refreshFollowingFeedIfNeeded();
      },
    );
  }

  Future<void> _openRecorder() async {
    await _presentFromReels<void>(
      () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CustomLibraryScreen()),
      ),
      onReturn: (_) => _refreshReels(),
    );
  }

  Future<void> _openComments(int index) async {
    if (index < 0 || index >= _reels.length) {
      return;
    }

    final reel = _reels[index];
    await _presentFromReels<void>(
      () => showReelCommentsSheet(
        context,
        ownerUid: reel.uid,
        fileName: reel.fileName,
        videoName: reel.videoName,
        onCommentCountChanged: (commentCount) {
          if (!mounted) {
            return;
          }
          setState(() => reel.commentCount = commentCount);
        },
      ),
    );
  }

  bool _canDeleteReel(_ReelItem reel) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    return currentUserId != null && currentUserId == reel.uid;
  }

  bool _canReportReel(_ReelItem reel) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    return currentUserId != null && currentUserId != reel.uid;
  }

  Future<String?> _showReportReasonDialog({
    required String title,
    required String hintText,
  }) async {
    final controller = TextEditingController();
    try {
      return await _presentFromReels<String>(
        () => showDialog<String>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: Text(title),
              content: TextField(
                controller: controller,
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                maxLength: 240,
                decoration: InputDecoration(hintText: hintText),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final reason = controller.text.trim();
                    if (reason.isEmpty) {
                      return;
                    }
                    Navigator.of(dialogContext).pop(reason);
                  },
                  child: const Text('Send report'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _reportReel(int index) async {
    if (index < 0 || index >= _reels.length) {
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _showSnackBar(
        'You must be logged in to report reels.',
        backgroundColor: Colors.red,
      );
      return;
    }

    final reel = _reels[index];
    if (!_canReportReel(reel)) {
      return;
    }

    final reason = await _showReportReasonDialog(
      title: 'Report reel',
      hintText: 'Tell the admin why this reel should be reviewed.',
    );
    if (!mounted || reason == null || reason.trim().isEmpty) {
      return;
    }

    final emailPrefix =
        currentUser.email != null && currentUser.email!.isNotEmpty
        ? currentUser.email!.split('@').first.trim()
        : null;
    try {
      final reporterProfile = await ReelsSocialService.loadUserProfile(
        uid: currentUser.uid,
        fallbackDisplayName: currentUser.displayName,
        fallbackUsername: emailPrefix,
        fallbackProfileImageUrl: currentUser.photoURL,
      );
      await AdminContentService.submitUserReport(
        reporterUid: currentUser.uid,
        contentType: 'video',
        targetPath: ReelsModerationService.reelRef(
          reel.uid,
          reel.fileName,
        ).path,
        reason: reason,
        contentOwnerUid: reel.uid,
        title: 'User report for ${reel.videoName}',
        previewText: 'Reel: ${reel.videoName}',
        reporterDisplayName: reporterProfile.displayName,
        reporterUsername: reporterProfile.username,
        reporterEmail: currentUser.email,
        metadata: <String, dynamic>{
          'fileName': reel.fileName,
          'videoName': reel.videoName,
          'reelOwnerUid': reel.uid,
          'reportedContentType': 'reel',
        },
      );
      _showSnackBar('Report sent to the admin for review.');
    } catch (error) {
      _showSnackBar(
        'Unable to send the report right now.',
        backgroundColor: Colors.red,
      );
    }
  }

  Future<void> _deleteReel(int index) async {
    if (index < 0 || index >= _reels.length) {
      return;
    }

    final reel = _reels[index];
    if (!_canDeleteReel(reel) || reel.isDeleteBusy) {
      return;
    }

    final confirmed = await _presentFromReels<bool>(
      () => showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: KawAIColors.cream,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Delete Reel',
            style: TextStyle(
              color: KawAIColors.deepTeal,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            'Delete "${reel.videoName}"? This cannot be undone.',
            style: const TextStyle(color: KawAIColors.ink),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) {
      return;
    }

    setState(() => reel.isDeleteBusy = true);
    try {
      reel.disposePlayer();
      await ReelsSocialService.deleteReel(
        ownerUid: reel.uid,
        fileName: reel.fileName,
      );
      if (!mounted) {
        return;
      }
      await _refreshReels();
      _showSnackBar('Reel deleted.', backgroundColor: Colors.red.shade700);
    } catch (e) {
      if (!mounted) {
        return;
      }
      _showSnackBar(
        'Unable to delete this reel right now.',
        backgroundColor: Colors.red,
      );
      if (_allReels.contains(reel) || _reels.contains(reel)) {
        setState(() => reel.isDeleteBusy = false);
      }
    }
  }

  Future<void> _loadReels() async {
    setState(() {
      _loadError = '';
      _isLoading = true;
    });
    try {
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      final followingUserIdsFuture = _loadFollowingUserIds();
      final ref = FirebaseStorage.instance.ref().child('Recorded');
      final result = await ref.listAll();
      final List<_ReelItem> items = [];

      await Future.wait(
        result.prefixes.map((folder) async {
          final uid = folder.name;
          final videos = await folder.listAll();
          final moderationRecords =
              await ReelsModerationService.loadReelRecords(
                videos.items.map(
                  (video) =>
                      ReelModerationTarget(ownerUid: uid, fileName: video.name),
                ),
              );
          final visibleVideos = videos.items
              .where((video) {
                final record =
                    moderationRecords[ReelsModerationService.reelDocId(
                      uid,
                      video.name,
                    )];
                return ReelsModerationService.isPublicReelVisible(record);
              })
              .toList(growable: false);
          if (visibleVideos.isEmpty) {
            return;
          }
          final profile = await _getUserProfile(uid);
          await Future.wait(
            visibleVideos.map((video) async {
              try {
                final record =
                    moderationRecords[ReelsModerationService.reelDocId(
                      uid,
                      video.name,
                    )];
                final results = await Future.wait([
                  video.getDownloadURL(),
                  video.getMetadata(),
                  ReelsSocialService.loadReelSocialState(
                    ownerUid: uid,
                    fileName: video.name,
                    currentUserId: currentUserId,
                  ),
                ]);
                final url = results[0] as String;
                final meta = results[1] as FullMetadata;
                final socialState = results[2] as ReelsSocialState;
                final preferredCaption = record?.rawData['videoName'];
                items.add(
                  _ReelItem(
                    uid: uid,
                    displayName: profile.displayName,
                    username: profile.username,
                    profileImageUrl: profile.profileImageUrl,
                    roleLabel: profile.roleLabel,
                    fileName: video.name,
                    videoName: VideoCaptionUtils.resolveCaption(
                      fileName: video.name,
                      metadata: meta,
                      preferredCaption: preferredCaption is String
                          ? preferredCaption
                          : null,
                    ),
                    downloadUrl: url,
                    updatedAt: meta.updated,
                    likeCount: socialState.likeCount,
                    commentCount: socialState.commentCount,
                    isLiked: socialState.isLiked,
                  ),
                );
              } catch (e) {
                debugPrint('Reels: error loading ${video.name}: $e');
              }
            }),
          );
        }),
      );

      items.sort(
        (a, b) =>
            (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)),
      );
      final followingUserIds = await followingUserIdsFuture;

      if (mounted) {
        setState(() {
          _allReels = items;
          _followingUserIds = followingUserIds;
          _isLoading = false;
          _loadError = items.isEmpty
              ? 'Found ${result.prefixes.length} folders but 0 videos loaded'
              : '';
        });
        await _applyFeedSelection(
          tab: _activeFeedTab,
          followingUserIds: followingUserIds,
        );
      }
    } catch (e) {
      debugPrint('Load reels FATAL: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = e.toString();
        });
      }
    }
  }

  Future<void> _refreshReels() async {
    _playRequestToken++;
    _disposeReelPlayers(_allReels);
    _userProfileCache.clear();

    if (mounted) {
      setState(() {
        _allReels = [];
        _reels = [];
        _isLoading = true;
        _currentIndex = 0;
      });
    }

    _resetFeedViewport();
    await _loadCurrentUserProfile(forceRefresh: true);
    await _loadReels();
  }

  Future<void> _prepareReel(int index) async {
    if (index < 0 || index >= _reels.length) return;
    final reel = _reels[index];
    reel.ensurePlayer();
    final generation = reel.playerGeneration;
    final startedPreparing = !reel.isInitialized && !reel.isPreparing;

    if (startedPreparing && mounted && _currentIndex == index) {
      setState(() {});
    }

    try {
      await reel.prepare(() async {
        final cached = _reelsCacheManager.getCachedFile(reel.fileName);
        if (cached != null) {
          debugPrint('Reels[$index]: priming from cache');
          await reel.player.open(Media(cached.path), play: false);
        } else {
          debugPrint('Reels[$index]: priming from URL');
          await reel.player.open(Media(reel.downloadUrl), play: false);
          _reelsCacheManager.downloadInBackground(
            reel.fileName,
            reel.downloadUrl,
          );
        }
      });

      if (reel.playerGeneration != generation || !reel.hasPlayer) return;
      reel.isInitialized = true;
      if (mounted && _currentIndex == index) {
        setState(() {});
      }
    } catch (e) {
      if (reel.playerGeneration == generation) {
        reel.isInitialized = false;
      }
      debugPrint('Prepare reel $index error: $e');
    }
  }

  Future<void> _activateReel(int index) async {
    if (!_isRouteVisible || index < 0 || index >= _reels.length) return;
    final requestToken = ++_playRequestToken;

    for (int i = 0; i < _reels.length; i++) {
      if (i != index && _reels[i].hasPlayer && _reels[i].isInitialized) {
        unawaited(_reels[i].player.pause());
      }
    }

    await _prepareReel(index);

    if (!mounted ||
        !_isRouteVisible ||
        requestToken != _playRequestToken ||
        _currentIndex != index ||
        !_reels[index].hasPlayer) {
      if (_reels[index].hasPlayer) {
        unawaited(_reels[index].player.pause());
      }
      return;
    }

    try {
      await _reels[index].player.play();
    } catch (e) {
      debugPrint('Activate reel $index error: $e');
    }
  }

  void _syncPlayersAround(int centerIndex) {
    for (int i = 0; i < _reels.length; i++) {
      if ((i - centerIndex).abs() <= _keepAliveRadius) {
        _reels[i].ensurePlayer();
      } else if (_reels[i].hasPlayer) {
        debugPrint(
          'Reels: disposing player[$i] because it is ${(i - centerIndex).abs()} away from $centerIndex',
        );
        _reels[i].disposePlayer();
      }
    }
  }

  void _primeAround(int centerIndex) {
    unawaited(_prepareReel(centerIndex + 1));
    unawaited(_prepareReel(centerIndex - 1));
    _prewarmCache(centerIndex + 2);
    _prewarmCache(centerIndex - 2);
  }

  // ── Pause ALL other active players before starting this one ───────────
  // Multiple players buffering simultaneously saturates the
  // BLASTBufferQueue (max 6 slots). Pausing them first drains the queue.
  // Pre-warm = download to cache only. Never creates a Player.
  // Creating a Player just to preload allocates a SurfaceView and consumes
  // buffer slots even when not visible — that's what caused the overflow.
  void _prewarmCache(int index) {
    if (index < 0 || index >= _reels.length) return;
    _reelsCacheManager.downloadInBackground(
      _reels[index].fileName,
      _reels[index].downloadUrl,
    );
  }

  void _onPageChanged(int index) {
    // 1. Pause the reel being left
    if (_currentIndex < _reels.length && _reels[_currentIndex].hasPlayer) {
      unawaited(_reels[_currentIndex].player.pause());
    }

    // 2. Dispose players outside the keep-alive window.
    //    Each disposed player releases its SurfaceView buffer slots,
    //    bringing the total back under the hardware limit of 6.
    for (int i = 0; i < _reels.length; i++) {
      if ((i - index).abs() > _keepAliveRadius && _reels[i].hasPlayer) {
        debugPrint(
          'Reels: disposing player[$i] — ${(i - index).abs()} away from $index',
        );
        _reels[i].disposePlayer();
      }
    }

    _syncPlayersAround(index);
    setState(() => _currentIndex = index);

    // 3. Play current reel
    unawaited(_activateReel(index));

    // 4. Cache-only pre-warm for adjacent reels (safe, no buffer cost)
    _primeAround(index);
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.substring(0, name.length.clamp(0, 2)).toUpperCase();
  }

  void _showCacheOptions() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text(
          'Cache',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Using ${_reelsCacheManager.fmtBytes(_reelsCacheManager.totalCacheBytes)} '
          'of cached video.\n\nVideos stream instantly and are saved locally '
          'for offline playback.\n\nAuto-clears after 7 days or when cache '
          'exceeds 300 MB.',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _reelsCacheManager.clearAll();
              for (final r in _reels) {
                r.isInitialized = false;
              }
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cache cleared'),
                    backgroundColor: Color(0xFF00782B),
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            },
            child: const Text(
              'Clear Cache',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  String _currentUserDisplayLabel() {
    final profileName = _currentUserProfile?.displayName.trim();
    if (profileName != null && profileName.isNotEmpty) {
      return profileName;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    final authName = currentUser?.displayName?.trim();
    if (authName != null && authName.isNotEmpty) {
      return authName;
    }

    final email = currentUser?.email?.trim();
    final emailPrefix = email != null && email.isNotEmpty
        ? email.split('@').first.trim()
        : null;
    if (emailPrefix != null && emailPrefix.isNotEmpty) {
      return emailPrefix;
    }

    return 'You';
  }

  String? _currentUserProfileImageUrl() {
    final profileImageUrl = _currentUserProfile?.profileImageUrl?.trim();
    if (profileImageUrl != null && profileImageUrl.isNotEmpty) {
      return profileImageUrl;
    }

    final authPhotoUrl = FirebaseAuth.instance.currentUser?.photoURL?.trim();
    if (authPhotoUrl != null && authPhotoUrl.isNotEmpty) {
      return authPhotoUrl;
    }

    return null;
  }

  Widget _buildBottomActionButton({
    required Widget child,
    required VoidCallback onTap,
    double size = 48,
    Color backgroundColor = const Color(0x66000000),
    Color borderColor = const Color(0x66FFFFFF),
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }

  Widget _buildNotificationsButton() {
    final stream = _unreadNotificationCountStream;

    return _buildBottomActionButton(
      onTap: () => unawaited(_openNotifications()),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Center(
            child: Icon(
              Icons.notifications_none_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          if (stream != null)
            StreamBuilder<int>(
              stream: stream,
              initialData: 0,
              builder: (context, snapshot) {
                final count = snapshot.data ?? 0;
                if (count <= 0) {
                  return const SizedBox.shrink();
                }

                final label = count > 9 ? '9+' : '$count';
                return Positioned(
                  top: 7,
                  right: 6,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildRecordButton() {
    return _buildBottomActionButton(
      onTap: () => unawaited(_openRecorder()),
      size: 56,
      backgroundColor: KawAIColors.cream,
      borderColor: KawAIColors.softGold,
      child: const Center(
        child: Icon(Icons.add, color: KawAIColors.deepTeal, size: 30),
      ),
    );
  }

  Widget _buildMyProfileButton() {
    final imageUrl = _currentUserProfileImageUrl();
    final displayLabel = _currentUserDisplayLabel();

    return _buildBottomActionButton(
      onTap: () => unawaited(_openOwnProfile()),
      padding: const EdgeInsets.all(3),
      child: imageUrl != null
          ? ClipOval(
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, __, ___) => Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF00782B),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      _getInitials(displayLabel),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            )
          : Container(
              decoration: const BoxDecoration(
                color: Color(0xFF00782B),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _getInitials(displayLabel),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildBottomActionBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: MediaQuery.of(context).padding.bottom + 20,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0x33000000),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildNotificationsButton(),
              const SizedBox(width: 16),
              _buildRecordButton(),
              const SizedBox(width: 16),
              _buildMyProfileButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopOverlayButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Material(
            color: const Color(0x26000000),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0x33FFFFFF)),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopFeedBar() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 12,
      right: 12,
      child: Row(
        children: [
          _buildTopOverlayButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onTap: () {
              _isRouteVisible = false;
              _suspendFeedPlayback();
              Navigator.pop(context);
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ReelsFeedTabBar(
              activeTab: _activeFeedTab,
              isBusy: _isSwitchingFeed,
              onSelectTab: (tab) => unawaited(_switchFeedTab(tab)),
            ),
          ),
          const SizedBox(width: 12),
          _buildTopOverlayButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onTap: () => unawaited(_refreshReels()),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF123D4A)),
      );
    }

    if (_reels.isEmpty) {
      return _emptyState();
    }

    return IgnorePointer(
      ignoring: _isSwitchingFeed,
      child: PageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
        itemCount: _reels.length,
        onPageChanged: _onPageChanged,
        itemBuilder: (context, index) {
          return _ReelCard(
            reel: _reels[index],
            isActive: index == _currentIndex,
            getInitials: _getInitials,
            onLike: () => _toggleLike(index),
            onOpenComments: () => _openComments(index),
            onOpenProfile: () => _openProfile(_reels[index]),
            canDeleteReel: _canDeleteReel(_reels[index]),
            canReportReel: _canReportReel(_reels[index]),
            onDeleteReel: () => _deleteReel(index),
            onReportReel: () => _reportReel(index),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: _buildFeedBody()),
          _buildTopFeedBar(),
          if (!_isLoading) _buildBottomActionBar(),
        ],
      ),
    );
  }

  Widget _emptyState() {
    final currentUser = FirebaseAuth.instance.currentUser;
    final title = _isFollowingFeed
        ? currentUser == null
              ? 'Sign in to use Following.'
              : _followingUserIds.isEmpty
              ? 'Your Following feed is empty.'
              : 'No reels from followed users yet.'
        : 'No reels yet.';
    final subtitle = _isFollowingFeed
        ? currentUser == null
              ? 'Sign in and follow creators to see their reels here.'
              : _followingUserIds.isEmpty
              ? 'Follow creators to build a reels feed from people you care about.'
              : 'When followed creators upload reels, they will appear here.'
        : 'Record your first sign to see it here.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 140, 32, 140),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isFollowingFeed
                  ? Icons.people_alt_outlined
                  : Icons.video_library_outlined,
              color: Colors.white24,
              size: 80,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(color: Colors.white54, fontSize: 13),
              textAlign: TextAlign.center,
            ),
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
                        Text(
                          'Error loading reels:',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _loadError,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isFollowingFeed
                  ? (_isSwitchingFeed
                        ? null
                        : () => unawaited(_switchFeedTab(_ReelsFeedTab.forYou)))
                  : () => unawaited(_openRecorder()),
              icon: Icon(
                _isFollowingFeed ? Icons.auto_awesome_rounded : Icons.videocam,
                size: 18,
              ),
              label: Text(_isFollowingFeed ? 'Go to For You' : 'Record a Sign'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF123D4A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Reel data model ──────────────────────────────────────────────────────────
//
//  Player lifecycle is now lazy + explicit:
//
//    ensurePlayer()  — creates Player + VideoController on demand
//    disposePlayer() — fully releases them, freeing SurfaceView buffer slots
//    hasPlayer       — lets the UI know whether to render the Video widget
//
//  Why this fixes BLASTBufferQueue:
//  The hardware buffer queue has 6 slots (4 + 2 extra). Each live Player
//  holds a SurfaceView that consumes slots even while paused. With 10 reels
//  loaded and all Players created up-front, you immediately exceed the limit.
//  By disposing players that are more than 1 position from the current reel,
//  we guarantee at most 3 players (prev, current, next) are alive at any time.
//
class _ReelsFeedTabBar extends StatelessWidget {
  const _ReelsFeedTabBar({
    required this.activeTab,
    required this.isBusy,
    required this.onSelectTab,
  });

  final _ReelsFeedTab activeTab;
  final bool isBusy;
  final ValueChanged<_ReelsFeedTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0x26000000),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _FeedTabButton(
                  label: 'For You',
                  isActive: activeTab == _ReelsFeedTab.forYou,
                  isBusy: isBusy && activeTab == _ReelsFeedTab.forYou,
                  onTap: () => onSelectTab(_ReelsFeedTab.forYou),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _FeedTabButton(
                  label: 'Following',
                  isActive: activeTab == _ReelsFeedTab.following,
                  isBusy: isBusy && activeTab == _ReelsFeedTab.following,
                  onTap: () => onSelectTab(_ReelsFeedTab.following),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedTabButton extends StatelessWidget {
  const _FeedTabButton({
    required this.label,
    required this.isActive,
    required this.isBusy,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final bool isBusy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive ? Colors.white.withOpacity(0.18) : Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: isActive
                ? Border.all(color: Colors.white.withOpacity(0.18))
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isBusy) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: TextStyle(
                  color: isActive ? Colors.white : Colors.white70,
                  fontSize: 13,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReelItem {
  final String uid;
  final String displayName;
  final String username;
  final String? profileImageUrl;
  final String roleLabel;
  final String fileName;
  final String videoName;
  final String downloadUrl;
  final DateTime? updatedAt;
  bool isInitialized = false;
  bool isLiked;
  int likeCount;
  int commentCount;
  bool isLikeBusy = false;
  bool isDeleteBusy = false;
  Future<void>? _prepareFuture;
  int _playerGeneration = 0;

  Player? _player;
  VideoController? _videoController;

  _ReelItem({
    required this.uid,
    required this.displayName,
    required this.username,
    required this.profileImageUrl,
    required this.roleLabel,
    required this.fileName,
    required this.videoName,
    required this.downloadUrl,
    required this.updatedAt,
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
  });

  bool get hasPlayer => _player != null;
  bool get isPreparing => _prepareFuture != null;
  int get playerGeneration => _playerGeneration;

  Player get player {
    assert(_player != null, 'Call ensurePlayer() before accessing player');
    return _player!;
  }

  VideoController get videoController {
    assert(
      _videoController != null,
      'Call ensurePlayer() before accessing videoController',
    );
    return _videoController!;
  }

  /// Creates the Player and VideoController if they don't exist yet.
  void ensurePlayer() {
    if (_player != null) return;
    _playerGeneration++;
    _player = Player();
    _videoController = VideoController(_player!);
    unawaited(_player!.setPlaylistMode(PlaylistMode.single));
  }

  Future<void> prepare(Future<void> Function() loader) {
    if (isInitialized) return Future.value();
    final existing = _prepareFuture;
    if (existing != null) return existing;

    late final Future<void> future;
    future = loader().whenComplete(() {
      if (identical(_prepareFuture, future)) {
        _prepareFuture = null;
      }
    });
    _prepareFuture = future;
    return future;
  }

  /// Fully disposes the Player and VideoController, releasing their
  /// SurfaceView buffer slots back to the hardware queue.
  void disposePlayer() {
    _playerGeneration++;
    _prepareFuture = null;
    unawaited(_player?.dispose());
    _player = null;
    _videoController = null;
    isInitialized = false;
  }
}

// ─── Single reel card ─────────────────────────────────────────────────────────

class _ReelCard extends StatefulWidget {
  final _ReelItem reel;
  final bool isActive;
  final String Function(String) getInitials;
  final Future<void> Function() onLike;
  final VoidCallback onOpenComments;
  final VoidCallback onOpenProfile;
  final bool canDeleteReel;
  final bool canReportReel;
  final Future<void> Function()? onDeleteReel;
  final Future<void> Function()? onReportReel;

  const _ReelCard({
    required this.reel,
    required this.isActive,
    required this.getInitials,
    required this.onLike,
    required this.onOpenComments,
    required this.onOpenProfile,
    required this.canDeleteReel,
    required this.canReportReel,
    this.onDeleteReel,
    this.onReportReel,
  });

  @override
  State<_ReelCard> createState() => _ReelCardState();
}

class _ReelCardState extends State<_ReelCard> {
  static const int _captionPreviewThreshold = 48;
  bool _showHeart = false;

  bool get _shouldShowFullCaptionButton {
    final caption = widget.reel.videoName.trim();
    return caption.length > _captionPreviewThreshold || caption.contains('\n');
  }

  void _onDoubleTap() {
    if (!widget.reel.isLiked) {
      unawaited(widget.onLike());
    }
    setState(() => _showHeart = true);
    Future.delayed(
      const Duration(milliseconds: 700),
      () => mounted ? setState(() => _showHeart = false) : null,
    );
  }

  Future<void> _showFullCaptionSheet() async {
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(maxHeight: maxHeight),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            decoration: const BoxDecoration(
              color: Color(0xFF102930),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.reel.username,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Full caption',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SelectableText(
                    widget.reel.videoName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAvatar() {
    final imageUrl = widget.reel.profileImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: 36,
          height: 36,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildInitialsAvatar(),
        ),
      );
    }
    return _buildInitialsAvatar();
  }

  Widget _buildInitialsAvatar() {
    return Center(
      child: Text(
        widget.getInitials(widget.reel.displayName),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final captionBottomOffset = bottomInset + 118;
    final actionColumnBottomOffset = bottomInset + 128;

    return GestureDetector(
      onDoubleTap: _onDoubleTap,
      onTap: () {
        if (!widget.reel.hasPlayer) return;
        widget.reel.player.state.playing
            ? widget.reel.player.pause()
            : widget.reel.player.play();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: Colors.black),

          // Only render Video when the player is alive.
          // Disposed players (far from current index) show black — this is
          // intentional; they will never be visible during normal scrolling.
          if (widget.reel.hasPlayer)
            Video(
              controller: widget.reel.videoController,
              controls: NoVideoControls,
              fit: BoxFit.cover,
            ),

          if (widget.isActive && !widget.reel.isInitialized)
            const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF123D4A),
                strokeWidth: 2,
              ),
            ),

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

          Positioned(
            left: 12,
            bottom: captionBottomOffset,
            right: 72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: widget.onOpenProfile,
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF00782B),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: _buildAvatar(),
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
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.reel.likeCount} likes',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.4,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.reel.videoName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.35,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (_shouldShowFullCaptionButton) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _showFullCaptionSheet,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withOpacity(0.12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                        side: BorderSide(color: Colors.white.withOpacity(0.14)),
                      ),
                    ),
                    icon: const Icon(Icons.expand_more_rounded, size: 16),
                    label: const Text(
                      'More',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),

          Positioned(
            right: 12,
            bottom: actionColumnBottomOffset,
            child: Column(
              children: [
                GestureDetector(
                  onTap: () => unawaited(widget.onLike()),
                  child: Column(
                    children: [
                      Icon(
                        widget.reel.isLiked
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: widget.reel.isLiked ? Colors.red : Colors.white,
                        size: 30,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${widget.reel.likeCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                GestureDetector(
                  onTap: widget.onOpenComments,
                  child: Column(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${widget.reel.commentCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.canDeleteReel || widget.canReportReel) ...[
                  const SizedBox(height: 24),
                  PopupMenuButton<_ReelAction>(
                    enabled:
                        (!widget.reel.isDeleteBusy &&
                            widget.onDeleteReel != null) ||
                        widget.onReportReel != null,
                    color: const Color(0xFF1F1F1F),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    onSelected: (action) {
                      if (action == _ReelAction.delete &&
                          widget.onDeleteReel != null) {
                        unawaited(widget.onDeleteReel!());
                      } else if (action == _ReelAction.report &&
                          widget.onReportReel != null) {
                        unawaited(widget.onReportReel!());
                      }
                    },
                    itemBuilder: (context) {
                      final items = <PopupMenuEntry<_ReelAction>>[];
                      if (widget.canReportReel) {
                        items.add(
                          const PopupMenuItem<_ReelAction>(
                            value: _ReelAction.report,
                            child: Text(
                              'Report reel',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        );
                      }
                      if (widget.canDeleteReel) {
                        items.add(
                          const PopupMenuItem<_ReelAction>(
                            value: _ReelAction.delete,
                            child: Text(
                              'Delete reel',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        );
                      }
                      return items;
                    },
                    icon: widget.reel.isDeleteBusy
                        ? const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.more_horiz_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
