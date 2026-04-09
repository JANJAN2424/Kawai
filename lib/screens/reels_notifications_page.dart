import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kamai/screens/reels_profile_page.dart';

class ReelsNotificationsPage extends StatefulWidget {
  const ReelsNotificationsPage({super.key, required this.userId});

  final String userId;

  @override
  State<ReelsNotificationsPage> createState() => _ReelsNotificationsPageState();
}

class _ReelsNotificationsPageState extends State<ReelsNotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ReelsSocialService.markAllNotificationsRead(userId: widget.userId),
      );
    });
  }

  String _getInitials(String value) {
    final cleaned = value.trim();
    if (cleaned.isEmpty) {
      return 'KA';
    }

    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }

    return cleaned.substring(0, cleaned.length.clamp(0, 2)).toUpperCase();
  }

  String _formatTimestamp(DateTime? dateTime) {
    if (dateTime == null) {
      return 'Just now';
    }

    final difference = DateTime.now().difference(dateTime);
    if (difference.inSeconds < 60) {
      return 'Just now';
    }
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    }
    if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    }
    if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    }
    return '${dateTime.month}/${dateTime.day}/${dateTime.year}';
  }

  String _truncate(String value, {int maxLength = 88}) {
    if (value.length <= maxLength) {
      return value;
    }
    return '${value.substring(0, maxLength - 3)}...';
  }

  String _titleFor(ReelsUserNotification notification) {
    final actor = notification.actorDisplayName.trim().isNotEmpty
        ? notification.actorDisplayName.trim()
        : '@${notification.actorUsername}';

    return switch (notification.type) {
      ReelsNotificationType.follow => '$actor started following you',
      ReelsNotificationType.comment => '$actor commented on your reel',
      ReelsNotificationType.like => '$actor liked your reel',
      ReelsNotificationType.moderation =>
        switch (notification.moderationAction) {
          'approved' =>
            notification.contentType == 'comment'
                ? 'Your comment was approved'
                : 'Your reel was approved',
          'flagged' =>
            notification.contentType == 'comment'
                ? 'Your comment violated the guidelines'
                : 'Your reel violated the guidelines',
          'deleted' =>
            notification.contentType == 'comment'
                ? 'Your comment was deleted'
                : 'Your reel was deleted',
          'removed' =>
            notification.contentType == 'comment'
                ? 'Your comment was removed'
                : 'Your reel was removed',
          _ => 'Admin updated your content',
        },
    };
  }

  String _subtitleFor(ReelsUserNotification notification) {
    if (notification.type == ReelsNotificationType.moderation) {
      final message = notification.message?.trim();
      if (message != null && message.isNotEmpty) {
        return _truncate(message);
      }

      if (notification.contentType == 'comment') {
        final comment = notification.commentText?.trim();
        if (comment != null && comment.isNotEmpty) {
          return '"${_truncate(comment)}"';
        }
      }

      final videoName = notification.videoName?.trim();
      if (videoName != null && videoName.isNotEmpty) {
        return _truncate(videoName, maxLength: 56);
      }

      return notification.contentType == 'comment'
          ? 'One of your comments'
          : 'One of your reels';
    }

    if (notification.type == ReelsNotificationType.comment) {
      final comment = notification.commentText?.trim();
      if (comment != null && comment.isNotEmpty) {
        return '"${_truncate(comment)}"';
      }
    }

    final videoName = notification.videoName?.trim();
    if (videoName != null && videoName.isNotEmpty) {
      return _truncate(videoName, maxLength: 56);
    }

    if (notification.type == ReelsNotificationType.follow) {
      return '@${notification.actorUsername}';
    }

    return 'Your reel';
  }

  IconData _iconFor(ReelsUserNotification notification) {
    return switch (notification.type) {
      ReelsNotificationType.follow => Icons.person_add_alt_1_rounded,
      ReelsNotificationType.comment => Icons.chat_bubble_rounded,
      ReelsNotificationType.like => Icons.favorite_rounded,
      ReelsNotificationType.moderation =>
        switch (notification.moderationAction) {
          'approved' => Icons.verified_rounded,
          'flagged' => Icons.gpp_bad_rounded,
          'deleted' => Icons.delete_forever_rounded,
          'removed' => Icons.gpp_bad_rounded,
          _ => Icons.admin_panel_settings_rounded,
        },
    };
  }

  Color _iconColorFor(ReelsUserNotification notification) {
    return switch (notification.type) {
      ReelsNotificationType.follow => const Color(0xFF123D4A),
      ReelsNotificationType.comment => const Color(0xFF123D4A),
      ReelsNotificationType.like => const Color(0xFFE53935),
      ReelsNotificationType.moderation =>
        switch (notification.moderationAction) {
          'approved' => const Color(0xFF00782B),
          'flagged' => const Color(0xFFD32F2F),
          'deleted' => const Color(0xFFD32F2F),
          'removed' => const Color(0xFFF57C00),
          _ => const Color(0xFF123D4A),
        },
    };
  }

  Widget _buildAvatar(ReelsUserNotification notification) {
    if (notification.type == ReelsNotificationType.moderation) {
      return Container(
        width: 54,
        height: 54,
        decoration: const BoxDecoration(
          color: Color(0xFF123D4A),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.admin_panel_settings_rounded,
          color: Colors.white,
          size: 28,
        ),
      );
    }

    final imageUrl = notification.actorProfileImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: 54,
          height: 54,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildInitialsAvatar(notification),
        ),
      );
    }

    return _buildInitialsAvatar(notification);
  }

  Widget _buildInitialsAvatar(ReelsUserNotification notification) {
    return Container(
      width: 54,
      height: 54,
      decoration: const BoxDecoration(
        color: Color(0xFF123D4A),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          _getInitials(notification.actorDisplayName),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationTile(ReelsUserNotification notification) {
    final accentColor = _iconColorFor(notification);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: notification.isRead
              ? const Color(0xFFE2EDE5)
              : const Color(0xFFB9E2C6),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _buildAvatar(notification),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    _iconFor(notification),
                    color: Colors.white,
                    size: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titleFor(notification),
                  style: TextStyle(
                    color: const Color(0xFF163B24),
                    fontSize: 15,
                    fontWeight: notification.isRead
                        ? FontWeight.w600
                        : FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _subtitleFor(notification),
                  style: const TextStyle(
                    color: Color(0xFF678474),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      _formatTimestamp(notification.createdAt),
                      style: const TextStyle(
                        color: Color(0xFF90A89A),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (!notification.isRead) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF123D4A),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 86,
            height: 86,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F5EA),
              borderRadius: BorderRadius.circular(28),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: Color(0xFF123D4A),
              size: 42,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'No notifications yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF12361F),
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Likes, comments, follows, and admin updates about your reels will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF6B8576),
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom + 24;

    return Scaffold(
      backgroundColor: const Color(0xFFF5FBF6),
      appBar: AppBar(
        backgroundColor: const Color(0xFF123D4A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Notifications',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<List<ReelsUserNotification>>(
        stream: ReelsSocialService.notificationsStream(userId: widget.userId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Colors.redAccent,
                      size: 42,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Unable to load notifications right now.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF163B24),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        setState(() {});
                      },
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF00782B)),
            );
          }

          final notifications = snapshot.data!;

          if (notifications.isEmpty) {
            return RefreshIndicator(
              color: const Color(0xFF00782B),
              onRefresh: () => ReelsSocialService.markAllNotificationsRead(
                userId: widget.userId,
              ),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomPadding),
                children: [_buildEmptyState()],
              ),
            );
          }

          return RefreshIndicator(
            color: const Color(0xFF00782B),
            onRefresh: () => ReelsSocialService.markAllNotificationsRead(
              userId: widget.userId,
            ),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return _buildNotificationTile(notifications[index]);
              },
            ),
          );
        },
      ),
    );
  }
}
