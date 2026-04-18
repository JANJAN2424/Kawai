import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:kamai/services/admin_content_service.dart';
import 'package:kamai/services/app_access_service.dart';
import 'package:kamai/services/auth_session_service.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'package:kamai/widgets/announcement_message_view.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with TickerProviderStateMixin {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  final _imagePicker = ImagePicker();
  late final TabController _tabs;
  late final Future<AppAccessProfile> _accessFuture;
  _AnnouncementImageSelection? _pendingAnnouncementImage;
  bool _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    _accessFuture = AppAccessService.ensureCurrentUserAccess();
    _tabs = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _publishAnnouncement() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final adminUid = FirebaseAuth.instance.currentUser?.uid;
    final title = _titleController.text.trim();
    final message = _messageController.text.trim();
    if (adminUid == null || title.isEmpty || message.isEmpty) {
      _snack('Enter both a title and a message.', Colors.red);
      return;
    }
    await AdminContentService.publishAnnouncement(
      title: title,
      message: message,
      adminUid: adminUid,
      imageBytes: _pendingAnnouncementImage?.bytes,
      imageFileName: _pendingAnnouncementImage?.fileName,
      imageContentType: _pendingAnnouncementImage?.contentType,
    );
    _titleController.clear();
    _messageController.clear();
    setState(() => _pendingAnnouncementImage = null);
    _snack('Announcement published.', KawAIColors.deepTeal);
  }

  Future<void> _editAnnouncement(AdminAnnouncement item) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) {
      return;
    }

    final updated = await _showRootDialog<_AnnouncementDraft>(
      (_) => _AnnouncementEditorDialog(
        initialTitle: item.title,
        initialMessage: item.message,
        initialImageUrl: item.imageUrl,
      ),
    );

    if (updated == null) {
      return;
    }

    final title = updated.title.trim();
    final message = updated.message.trim();
    if (title.isEmpty || message.isEmpty) {
      _snack('Announcement title and message cannot be empty.', Colors.red);
      return;
    }

    await AdminContentService.updateAnnouncement(
      announcementId: item.id,
      title: title,
      message: message,
      imageBytes: updated.imageSelection?.bytes,
      imageFileName: updated.imageSelection?.fileName,
      imageContentType: updated.imageSelection?.contentType,
      removeImage: updated.removeImage,
    );
    _snack('Announcement updated.', KawAIColors.deepTeal);
  }

  Future<void> _pickPendingAnnouncementImage() async {
    try {
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (picked == null) {
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted) {
        return;
      }
      setState(() {
        _pendingAnnouncementImage = _AnnouncementImageSelection(
          bytes: bytes,
          fileName: picked.name,
          contentType: _announcementImageContentType(picked.name),
        );
      });
    } catch (error) {
      _snack('Unable to attach image.', Colors.red);
    }
  }

  void _removePendingAnnouncementImage() {
    setState(() => _pendingAnnouncementImage = null);
  }

  Future<void> _deleteAnnouncement(AdminAnnouncement item) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete announcement?'),
        content: Text('Delete "${item.title}" permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) {
      return;
    }

    await AdminContentService.deleteAnnouncement(item.id);
    _snack('Announcement deleted.', Colors.red);
  }

  Future<void> _approveQueue(AdminQueueItem item) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid;
    if (adminUid == null) {
      return;
    }
    await AdminContentService.approveQueueItem(item: item, adminUid: adminUid);
    _snack('Content approved.', KawAIColors.jade);
  }

  Future<void> _removeQueue(AdminQueueItem item) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid;
    if (adminUid == null) {
      return;
    }
    await AdminContentService.removeQueueItem(item: item, adminUid: adminUid);
    _snack('Content removed from public view.', Colors.red);
  }

  Future<void> _approveVideo(AdminVideoItem item) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid;
    if (adminUid == null) {
      return;
    }
    await AdminContentService.approveVideo(item: item, adminUid: adminUid);
    _snack('${item.videoName} is now live.', KawAIColors.jade);
  }

  Future<void> _hideVideo(AdminVideoItem item) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid;
    if (adminUid == null) {
      return;
    }
    await AdminContentService.hideVideo(item: item, adminUid: adminUid);
    _snack('${item.videoName} was hidden.', Colors.red);
  }

  Future<void> _deleteVideo(AdminVideoItem item) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid;
    if (adminUid == null) {
      return;
    }
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this video?'),
        content: Text(
          'This permanently deletes ${item.videoName}, its file, comments, likes, and related alerts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) {
      return;
    }
    await AdminContentService.deleteVideo(item: item, adminUid: adminUid);
    _snack('${item.videoName} was deleted.', Colors.red);
  }

  void _openAdminTarget(String target) {
    final index = switch (target.toLowerCase()) {
      'admin_videos' => 1,
      'admin_review' => 2,
      'admin_alerts' => 3,
      'admin_announcements' => 4,
      _ => 0,
    };
    _tabs.animateTo(index);
  }

  Future<void> _signOut() async {
    if (_isSigningOut) {
      return;
    }

    setState(() => _isSigningOut = true);
    try {
      await AuthSessionService.signOutEverywhere();
      if (!mounted) {
        return;
      }
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil('/landing', (route) => false);
    } catch (error) {
      if (!mounted) {
        return;
      }
      _snack('Unable to log out right now.', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  void _snack(String text, Color color) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<T?> _showRootDialog<T>(WidgetBuilder builder) {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    return showDialog<T>(
      context: rootNavigator.context,
      useRootNavigator: true,
      builder: builder,
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final compact = width < 700;

    return PreferredSize(
      preferredSize: Size.fromHeight(compact ? 118 : 136),
      child: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: compact ? 62 : 78,
        backgroundColor: KawAIColors.deepTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 18,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Moderator Dashboard', overflow: TextOverflow.ellipsis),
            if (!compact) ...[
              const SizedBox(height: 4),
              Text(
                'Live moderation, uploads, alerts, and announcements.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white.withOpacity(0.82),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              onPressed: _isSigningOut
                  ? null
                  : () {
                      _signOut();
                    },
              tooltip: 'Log out',
              icon: _isSigningOut
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.logout_rounded),
            ),
          ),
        ],
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF123D4A), Color(0xFF1E5A62)],
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TabBar(
              controller: _tabs,
              isScrollable: true,
              dividerColor: Colors.transparent,
              indicatorColor: KawAIColors.softGold,
              indicatorWeight: 3,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: const [
                Tab(icon: Icon(Icons.grid_view_rounded), text: 'Overview'),
                Tab(icon: Icon(Icons.ondemand_video_rounded), text: 'Videos'),
                Tab(icon: Icon(Icons.fact_check_rounded), text: 'Review'),
                Tab(
                  icon: Icon(Icons.notifications_active_rounded),
                  text: 'Alerts',
                ),
                Tab(icon: Icon(Icons.campaign_rounded), text: 'Announce'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppAccessProfile>(
      future: _accessFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: KawAIColors.deepTeal,
            body: Center(child: CircularProgressIndicator(color: Colors.white)),
          );
        }
        if (snapshot.data?.isAdmin != true) {
          return const Scaffold(
            body: Center(child: Text('Moderator access only.')),
          );
        }
        return Scaffold(
          backgroundColor: KawAIColors.mist,
          appBar: _buildAppBar(context),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE7F4EF),
                  Color(0xFFF7FBF8),
                  Color(0xFFFFF7E8),
                ],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1220),
                  child: Padding(
                    padding: EdgeInsets.all(
                      MediaQuery.of(context).size.width < 640 ? 12 : 18,
                    ),
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        const _OverviewTab(),
                        _VideosTab(
                          onApprove: _approveVideo,
                          onHide: _hideVideo,
                          onDelete: _deleteVideo,
                        ),
                        _ReviewTab(
                          onApprove: _approveQueue,
                          onRemove: _removeQueue,
                        ),
                        _AlertsTab(onOpenTarget: _openAdminTarget),
                        _AnnouncementTab(
                          titleController: _titleController,
                          messageController: _messageController,
                          selectedImage: _pendingAnnouncementImage,
                          onPickImage: _pickPendingAnnouncementImage,
                          onRemoveImage: _removePendingAnnouncementImage,
                          onPublish: _publishAnnouncement,
                          onEdit: _editAnnouncement,
                          onDelete: _deleteAnnouncement,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AdminOverviewStats>(
      stream: AdminContentService.overviewStatsStream(),
      builder: (context, snapshot) {
        final stats =
            snapshot.data ??
            const AdminOverviewStats(
              pendingReviews: 0,
              unreadAlerts: 0,
              activeAnnouncements: 0,
              totalUsers: 0,
              totalVideos: 0,
              liveVideos: 0,
              hiddenVideos: 0,
            );
        final statCards = [
          _Stat(
            title: 'Pending review',
            value: stats.pendingReviews,
            color: KawAIColors.gold,
            note: 'Waiting for moderation',
          ),
          _Stat(
            title: 'Unread alerts',
            value: stats.unreadAlerts,
            color: Colors.red.shade400,
            note: 'Need admin attention',
          ),
          _Stat(
            title: 'Announcements',
            value: stats.activeAnnouncements,
            color: KawAIColors.jade,
            note: 'Currently active',
          ),
          _Stat(
            title: 'Users',
            value: stats.totalUsers,
            color: KawAIColors.deepTeal,
            note: 'Registered accounts',
          ),
          _Stat(
            title: 'Videos',
            value: stats.totalVideos,
            color: KawAIColors.oceanTeal,
            note: 'Tracked uploads',
          ),
          _Stat(
            title: 'Visible videos',
            value: stats.liveVideos,
            color: KawAIColors.jade,
            note: '${stats.hiddenVideos} hidden or blocked',
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 1080
                ? 3
                : width >= 700
                ? 2
                : 1;
            final mainAxisExtent = width < 480 ? 170.0 : 162.0;

            return ListView(
              padding: EdgeInsets.zero,
              children: [
                Container(
                  padding: EdgeInsets.all(width < 640 ? 16 : 20),
                  decoration: BoxDecoration(
                    gradient: KawAIGradients.hero,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const _HeroHighlights(),
                ),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: statCards.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    mainAxisExtent: mainAxisExtent,
                  ),
                  itemBuilder: (context, index) => statCards[index],
                ),
                const SizedBox(height: 16),
                const _Shell(
                  child: Text(
                    'The dashboard runs on live Firestore streams. Counts, review items, alerts, announcements, and uploaded videos update without a manual refresh.',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _HeroHighlights extends StatelessWidget {
  const _HeroHighlights();

  @override
  Widget build(BuildContext context) {
    const items = [
      _HeroChipData(
        icon: Icons.bolt_rounded,
        title: 'Live sync',
        subtitle: 'Counts and content update instantly.',
      ),
      _HeroChipData(
        icon: Icons.ondemand_video_rounded,
        title: 'Video control',
        subtitle: 'Preview, hide, restore, and delete uploads.',
      ),
      _HeroChipData(
        icon: Icons.notifications_active_rounded,
        title: 'Push ready',
        subtitle: 'Notification taps can open the right moderator tab.',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 960
            ? 3
            : width >= 560
            ? 2
            : 1;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: 102,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            return _HeroChip(
              icon: item.icon,
              title: item.title,
              subtitle: item.subtitle,
            );
          },
        );
      },
    );
  }
}

class _HeroChipData {
  const _HeroChipData({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;
}

String _announcementImageContentType(String fileName) {
  final lower = fileName.trim().toLowerCase();
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  if (lower.endsWith('.gif')) {
    return 'image/gif';
  }
  return 'image/jpeg';
}

class _AnnouncementImageSelection {
  const _AnnouncementImageSelection({
    required this.bytes,
    required this.fileName,
    required this.contentType,
  });

  final Uint8List bytes;
  final String fileName;
  final String contentType;
}

class _AnnouncementDraft {
  const _AnnouncementDraft({
    required this.title,
    required this.message,
    this.imageSelection,
    this.removeImage = false,
  });

  final String title;
  final String message;
  final _AnnouncementImageSelection? imageSelection;
  final bool removeImage;
}

class _AnnouncementEditorDialog extends StatefulWidget {
  const _AnnouncementEditorDialog({
    required this.initialTitle,
    required this.initialMessage,
    this.initialImageUrl,
  });

  final String initialTitle;
  final String initialMessage;
  final String? initialImageUrl;

  @override
  State<_AnnouncementEditorDialog> createState() =>
      _AnnouncementEditorDialogState();
}

class _AnnouncementEditorDialogState extends State<_AnnouncementEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _messageController;
  final _imagePicker = ImagePicker();
  _AnnouncementImageSelection? _selectedImage;
  bool _removeExistingImage = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _messageController = TextEditingController(text: widget.initialMessage);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (picked == null) {
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedImage = _AnnouncementImageSelection(
          bytes: bytes,
          fileName: picked.name,
          contentType: _announcementImageContentType(picked.name),
        );
        _removeExistingImage = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to attach image.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _removeImage() {
    setState(() {
      _selectedImage = null;
      _removeExistingImage = widget.initialImageUrl?.isNotEmpty == true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasCurrentNetworkImage =
        widget.initialImageUrl?.trim().isNotEmpty == true &&
        !_removeExistingImage;

    return AlertDialog(
      title: const Text('Edit announcement'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Announcement title',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _messageController,
                minLines: 4,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Announcement message',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.attach_file_rounded),
                    label: Text(
                      _selectedImage != null || hasCurrentNetworkImage
                          ? 'Replace image'
                          : 'Attach image',
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_selectedImage != null || hasCurrentNetworkImage)
                    TextButton.icon(
                      onPressed: _removeImage,
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Remove'),
                    ),
                ],
              ),
              if (_selectedImage != null || hasCurrentNetworkImage) ...[
                const SizedBox(height: 12),
                _AnnouncementImagePreview(
                  memoryBytes: _selectedImage?.bytes,
                  imageUrl: hasCurrentNetworkImage
                      ? widget.initialImageUrl
                      : null,
                  fileName: _selectedImage?.fileName,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop(
              _AnnouncementDraft(
                title: _titleController.text,
                message: _messageController.text,
                imageSelection: _selectedImage,
                removeImage: _removeExistingImage,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _VideosTab extends StatefulWidget {
  const _VideosTab({
    required this.onApprove,
    required this.onHide,
    required this.onDelete,
  });

  final ValueChanged<AdminVideoItem> onApprove;
  final ValueChanged<AdminVideoItem> onHide;
  final ValueChanged<AdminVideoItem> onDelete;

  @override
  State<_VideosTab> createState() => _VideosTabState();
}

class _VideosTabState extends State<_VideosTab> {
  final _searchController = TextEditingController();
  String _filter = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AdminVideoItem> _filterItems(List<AdminVideoItem> items) {
    final q = _searchController.text.trim().toLowerCase();
    return items
        .where((item) {
          final byState = switch (_filter) {
            'live' => item.isLive,
            'review' => item.needsReview,
            'hidden' => !item.isLive,
            _ => true,
          };
          final byQuery =
              q.isEmpty ||
              item.videoName.toLowerCase().contains(q) ||
              item.ownerName.toLowerCase().contains(q) ||
              item.ownerEmail.toLowerCase().contains(q) ||
              item.fileName.toLowerCase().contains(q);
          return byState && byQuery;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Shell(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Uploaded videos',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(color: KawAIColors.deepTeal),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search by title, owner, email, or filename',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['all', 'live', 'review', 'hidden']
                    .map((item) {
                      return ChoiceChip(
                        label: Text(
                          item == 'all'
                              ? 'All'
                              : item[0].toUpperCase() + item.substring(1),
                        ),
                        selected: _filter == item,
                        onSelected: (_) => setState(() => _filter = item),
                      );
                    })
                    .toList(growable: false),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: StreamBuilder<List<AdminVideoItem>>(
            stream: AdminContentService.adminVideosStream(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: KawAIColors.deepTeal),
                );
              }

              final items = _filterItems(snapshot.data!);
              if (items.isEmpty) {
                return const _Shell(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No videos match the current search and filter.',
                      ),
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final ownerSummary = item.ownerEmail.isEmpty
                      ? item.ownerName
                      : '${item.ownerName} - ${item.ownerEmail}';

                  return _Shell(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 720;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (compact) ...[
                              Text(
                                item.videoName,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 8),
                              Text(ownerSummary),
                              const SizedBox(height: 4),
                              Text(
                                'File: ${item.fileName}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _pill(
                                    item.visibilityStatus,
                                    item.isLive
                                        ? KawAIColors.mint
                                        : Colors.red.withOpacity(0.12),
                                    item.isLive
                                        ? KawAIColors.jade
                                        : Colors.red.shade700,
                                  ),
                                  _pill(
                                    item.moderationStatus,
                                    KawAIColors.softGold.withOpacity(0.35),
                                    KawAIColors.deepTeal,
                                  ),
                                ],
                              ),
                            ] else ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.videoName,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(ownerSummary),
                                        const SizedBox(height: 4),
                                        Text(
                                          'File: ${item.fileName}',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: Wrap(
                                      alignment: WrapAlignment.end,
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _pill(
                                          item.visibilityStatus,
                                          item.isLive
                                              ? KawAIColors.mint
                                              : Colors.red.withOpacity(0.12),
                                          item.isLive
                                              ? KawAIColors.jade
                                              : Colors.red.shade700,
                                        ),
                                        _pill(
                                          item.moderationStatus,
                                          KawAIColors.softGold.withOpacity(
                                            0.35,
                                          ),
                                          KawAIColors.deepTeal,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 16,
                              runSpacing: 8,
                              children: [
                                Text(
                                  'Likes: ${item.likeCount}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  'Comments: ${item.commentCount}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  'Updated: ${_dt(item.updatedAt)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            if (item.moderationSummary.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(item.moderationSummary),
                            ],
                            if (item.categories.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: item.categories
                                    .map((e) => Chip(label: Text(e)))
                                    .toList(growable: false),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () {
                                    showDialog<void>(
                                      context: context,
                                      builder: (_) =>
                                          _VideoPreviewDialog(item: item),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.play_circle_outline_rounded,
                                  ),
                                  label: const Text('Preview'),
                                ),
                                FilledButton.icon(
                                  onPressed: item.isLive
                                      ? () => widget.onHide(item)
                                      : () => widget.onApprove(item),
                                  icon: Icon(
                                    item.isLive
                                        ? Icons.visibility_off_rounded
                                        : Icons.public_rounded,
                                  ),
                                  label: Text(
                                    item.isLive ? 'Hide video' : 'Make live',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => widget.onDelete(item),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red.shade700,
                                    side: BorderSide(
                                      color: Colors.red.shade200,
                                    ),
                                  ),
                                  label: const Text('Delete'),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ReviewTab extends StatelessWidget {
  const _ReviewTab({required this.onApprove, required this.onRemove});

  final ValueChanged<AdminQueueItem> onApprove;
  final ValueChanged<AdminQueueItem> onRemove;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AdminQueueItem>>(
      stream: AdminContentService.flaggedContentStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: KawAIColors.deepTeal),
          );
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const _Shell(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No flagged content is waiting for review.'),
              ),
            ),
          );
        }
        return ListView.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = items[index];
            final reporterDisplayName =
                item.metadata['reporterDisplayName']?.toString().trim() ?? '';
            final reporterUsername =
                item.metadata['reporterUsername']?.toString().trim() ?? '';
            final reporterEmail =
                item.metadata['reporterEmail']?.toString().trim() ?? '';
            final reportReason =
                item.metadata['reportReason']?.toString().trim() ?? '';
            return _Shell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill(
                        item.contentType.toUpperCase(),
                        KawAIColors.softGold.withOpacity(0.4),
                        KawAIColors.deepTeal,
                      ),
                      _pill(
                        item.aiDecision,
                        Colors.red.withOpacity(0.12),
                        Colors.red.shade700,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (item.previewText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(item.previewText),
                  ],
                  if (item.aiSummary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      item.aiSummary,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  if (reporterDisplayName.isNotEmpty ||
                      reporterUsername.isNotEmpty ||
                      reporterEmail.isNotEmpty ||
                      reportReason.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: KawAIColors.mint.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: KawAIColors.deepTeal.withOpacity(0.12),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'User report details',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: KawAIColors.deepTeal,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          if (reporterDisplayName.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('Reporter: $reporterDisplayName'),
                          ],
                          if (reporterUsername.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Username: @${reporterUsername.replaceFirst('@', '')}',
                            ),
                          ],
                          if (reporterEmail.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text('Email: $reporterEmail'),
                          ],
                          if (reportReason.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text('Reason: $reportReason'),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (item.categories.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: item.categories
                          .map((e) => Chip(label: Text(e)))
                          .toList(growable: false),
                    ),
                  ],
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 560) {
                        return Column(
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => onRemove(item),
                                icon: const Icon(Icons.visibility_off_rounded),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red.shade700,
                                  side: BorderSide(color: Colors.red.shade200),
                                ),
                                label: const Text('Remove'),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => onApprove(item),
                                icon: const Icon(Icons.check_circle_rounded),
                                label: const Text('Approve'),
                              ),
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => onRemove(item),
                              icon: const Icon(Icons.visibility_off_rounded),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red.shade700,
                                side: BorderSide(color: Colors.red.shade200),
                              ),
                              label: const Text('Remove'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => onApprove(item),
                              icon: const Icon(Icons.check_circle_rounded),
                              label: const Text('Approve'),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _AlertsTab extends StatelessWidget {
  const _AlertsTab({required this.onOpenTarget});

  final ValueChanged<String> onOpenTarget;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AdminNotificationItem>>(
      stream: AdminContentService.adminNotificationsStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: KawAIColors.deepTeal),
          );
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const _Shell(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No admin alerts yet.'),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: EdgeInsets.zero,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = items[index];
            final target =
                item.metadata['target']?.toString().trim().toLowerCase() ?? '';
            return _Shell(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 700;
                  final content = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: KawAIColors.deepTeal,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(item.message),
                      const SizedBox(height: 6),
                      Text(
                        _dt(item.createdAt),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  );

                  final actions = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (target.isNotEmpty)
                        TextButton(
                          onPressed: () => onOpenTarget(target),
                          child: const Text('Open'),
                        ),
                      if (!item.isRead)
                        FilledButton.tonal(
                          onPressed: () =>
                              AdminContentService.markNotificationRead(item.id),
                          child: const Text('Mark read'),
                        ),
                    ],
                  );

                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: item.isRead
                                  ? KawAIColors.mint
                                  : Colors.red.withOpacity(0.12),
                              child: Icon(
                                item.isRead
                                    ? Icons.done_all_rounded
                                    : Icons.notification_important_rounded,
                                color: item.isRead
                                    ? KawAIColors.jade
                                    : Colors.red.shade700,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(child: content),
                          ],
                        ),
                        if (target.isNotEmpty || !item.isRead) ...[
                          const SizedBox(height: 12),
                          actions,
                        ],
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: item.isRead
                            ? KawAIColors.mint
                            : Colors.red.withOpacity(0.12),
                        child: Icon(
                          item.isRead
                              ? Icons.done_all_rounded
                              : Icons.notification_important_rounded,
                          color: item.isRead
                              ? KawAIColors.jade
                              : Colors.red.shade700,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: content),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: actions,
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _AnnouncementTab extends StatelessWidget {
  const _AnnouncementTab({
    required this.titleController,
    required this.messageController,
    required this.selectedImage,
    required this.onPickImage,
    required this.onRemoveImage,
    required this.onPublish,
    required this.onEdit,
    required this.onDelete,
  });

  final TextEditingController titleController;
  final TextEditingController messageController;
  final _AnnouncementImageSelection? selectedImage;
  final VoidCallback onPickImage;
  final VoidCallback onRemoveImage;
  final VoidCallback onPublish;
  final ValueChanged<AdminAnnouncement> onEdit;
  final ValueChanged<AdminAnnouncement> onDelete;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Shell(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Publish dashboard announcement',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(color: KawAIColors.deepTeal),
              ),
              const SizedBox(height: 8),
              Text(
                'Each user sees the latest active announcement once on their dashboard.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Links like https://example.com will appear as openable and copyable links.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: KawAIColors.mutedInk),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Announcement title',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: messageController,
                minLines: 4,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Announcement message',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: onPickImage,
                    icon: const Icon(Icons.attach_file_rounded),
                    label: Text(
                      selectedImage != null ? 'Replace image' : 'Attach image',
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (selectedImage != null)
                    TextButton.icon(
                      onPressed: onRemoveImage,
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Remove'),
                    ),
                ],
              ),
              if (selectedImage != null) ...[
                const SizedBox(height: 12),
                _AnnouncementImagePreview(
                  memoryBytes: selectedImage!.bytes,
                  fileName: selectedImage!.fileName,
                ),
              ],
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: onPublish,
                  icon: const Icon(Icons.campaign_rounded),
                  label: const Text('Publish'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<AdminAnnouncement>>(
          stream: AdminContentService.announcementsStream(),
          builder: (context, snapshot) {
            final items = snapshot.data ?? const <AdminAnnouncement>[];
            if (items.isEmpty) {
              return const _Shell(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No announcements yet.'),
                  ),
                ),
              );
            }
            return Column(
              children: items
                  .map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _Shell(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final compact = constraints.maxWidth < 700;
                            final content = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Text(
                                      item.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: KawAIColors.deepTeal,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    _pill(
                                      item.isActive ? 'Active' : 'Inactive',
                                      item.isActive
                                          ? KawAIColors.mint
                                          : Colors.grey.shade200,
                                      item.isActive
                                          ? KawAIColors.jade
                                          : KawAIColors.mutedInk,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                AnnouncementMessageView(message: item.message),
                                if (item.imageUrl != null) ...[
                                  const SizedBox(height: 12),
                                  _AnnouncementImagePreview(
                                    imageUrl: item.imageUrl,
                                  ),
                                ],
                              ],
                            );

                            final actions = Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                TextButton(
                                  onPressed: () => onEdit(item),
                                  child: const Text('Edit'),
                                ),
                                if (item.isActive)
                                  TextButton(
                                    onPressed: () =>
                                        AdminContentService.deactivateAnnouncement(
                                          item.id,
                                        ),
                                    child: const Text('Deactivate'),
                                  ),
                                TextButton(
                                  onPressed: () => onDelete(item),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.red.shade700,
                                  ),
                                  child: const Text('Delete'),
                                ),
                              ],
                            );

                            if (compact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  content,
                                  const SizedBox(height: 12),
                                  actions,
                                ],
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: content),
                                const SizedBox(width: 12),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 220,
                                  ),
                                  child: actions,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    );
                  })
                  .toList(growable: false),
            );
          },
        ),
      ],
    );
  }
}

class _AnnouncementImagePreview extends StatelessWidget {
  const _AnnouncementImagePreview({
    this.memoryBytes,
    this.imageUrl,
    this.fileName,
  });

  final Uint8List? memoryBytes;
  final String? imageUrl;
  final String? fileName;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (memoryBytes != null) {
      child = Image.memory(
        memoryBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const _AnnouncementImageFallback(),
      );
    } else if (imageUrl?.trim().isNotEmpty == true) {
      child = Image.network(
        imageUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const _AnnouncementImageFallback(),
      );
    } else {
      child = const _AnnouncementImageFallback();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: double.infinity,
            height: 180,
            child: DecoratedBox(
              decoration: BoxDecoration(color: KawAIColors.mist),
              child: child,
            ),
          ),
        ),
        if (fileName != null && fileName!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            fileName!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: KawAIColors.mutedInk),
          ),
        ],
      ],
    );
  }
}

class _AnnouncementImageFallback extends StatelessWidget {
  const _AnnouncementImageFallback();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: KawAIColors.mutedInk,
        size: 34,
      ),
    );
  }
}

class _VideoPreviewDialog extends StatefulWidget {
  const _VideoPreviewDialog({required this.item});

  final AdminVideoItem item;

  @override
  State<_VideoPreviewDialog> createState() => _VideoPreviewDialogState();
}

class _VideoPreviewDialogState extends State<_VideoPreviewDialog> {
  Player? _player;
  VideoController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final url = await AdminContentService.loadVideoDownloadUrl(widget.item);
      if (url == null || url.isEmpty) {
        setState(() {
          _loading = false;
          _error = 'The uploaded file could not be found in storage.';
        });
        return;
      }
      final player = Player();
      final controller = VideoController(player);
      await player.open(Media(url), play: false);
      if (!mounted) {
        await player.dispose();
        return;
      }
      setState(() {
        _player = player;
        _controller = controller;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.82;
    return Dialog(
      backgroundColor: KawAIColors.deepTeal,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxHeight),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.item.videoName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: _loading
                        ? const ColoredBox(
                            color: Colors.black,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                          )
                        : _error != null
                        ? ColoredBox(
                            color: Colors.black,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                          )
                        : Video(controller: _controller!),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withOpacity(0.16)),
      ),
      child: Row(
        children: [
          Icon(icon, color: KawAIColors.softGold),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withOpacity(0.82),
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

class _Stat extends StatelessWidget {
  const _Stat({
    required this.title,
    required this.value,
    required this.color,
    required this.note,
  });

  final String title;
  final int value;
  final Color color;
  final String note;

  @override
  Widget build(BuildContext context) {
    return _Shell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: value.toDouble()),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            builder: (context, animated, _) => Text(
              animated.round().toString(),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: KawAIColors.deepTeal,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.86),
        borderRadius: BorderRadius.circular(28),
        boxShadow: KawAIShadows.soft,
      ),
      child: child,
    );
  }
}

Widget _pill(String label, Color background, Color foreground) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: TextStyle(color: foreground, fontWeight: FontWeight.w800),
    ),
  );
}

String _dt(DateTime? value) {
  if (value == null) {
    return 'Unknown';
  }
  String two(int value) => value.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} ${two(value.hour)}:${two(value.minute)}';
}
