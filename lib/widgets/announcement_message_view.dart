import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'package:url_launcher/url_launcher.dart';

class AnnouncementMessageView extends StatelessWidget {
  const AnnouncementMessageView({
    super.key,
    required this.message,
    this.textStyle,
  });

  final String message;
  final TextStyle? textStyle;

  static final RegExp _linkPattern = RegExp(
    r'((?:https?:\/\/|www\.)[^\s<>()]+)',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final links = _extractLinks(message);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectionArea(
          child: Text(
            message,
            style: textStyle ?? const TextStyle(color: KawAIColors.ink),
          ),
        ),
        if (links.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Links',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: KawAIColors.deepTeal,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final link in links) ...[
            _AnnouncementLinkTile(link: link),
            if (link != links.last) const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }

  static List<String> _extractLinks(String message) {
    final matches = _linkPattern.allMatches(message);
    final links = <String>[];
    final seen = <String>{};

    for (final match in matches) {
      final raw = match.group(0);
      if (raw == null || raw.trim().isEmpty) {
        continue;
      }

      final cleaned = _cleanLink(raw);
      final fingerprint = cleaned.toLowerCase();
      if (cleaned.isEmpty || !seen.add(fingerprint)) {
        continue;
      }

      links.add(cleaned);
    }

    return links;
  }

  static String _cleanLink(String value) {
    var result = value.trim();
    const trailingPunctuation = '.,!?;:)]}';
    while (result.isNotEmpty &&
        trailingPunctuation.contains(result[result.length - 1])) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }
}

class _AnnouncementLinkTile extends StatelessWidget {
  const _AnnouncementLinkTile({required this.link});

  final String link;

  Uri? get _launchUri {
    final normalized = link.toLowerCase().startsWith('http')
        ? link
        : 'https://$link';
    return Uri.tryParse(normalized);
  }

  Future<void> _openLink(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final uri = _launchUri;
    if (uri == null) {
      _showSnackBar(
        messenger,
        'This link is not valid.',
        backgroundColor: Colors.red,
      );
      return;
    }

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        _showSnackBar(
          messenger,
          'Unable to open the link right now.',
          backgroundColor: Colors.red,
        );
      }
    } catch (_) {
      _showSnackBar(
        messenger,
        'Unable to open the link right now.',
        backgroundColor: Colors.red,
      );
    }
  }

  Future<void> _copyLink(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: link));
    _showSnackBar(messenger, 'Link copied.');
  }

  void _showSnackBar(
    ScaffoldMessengerState? messenger,
    String message, {
    Color backgroundColor = KawAIColors.deepTeal,
  }) {
    messenger?.showSnackBar(
      SnackBar(content: Text(message), backgroundColor: backgroundColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KawAIColors.deepTeal.withOpacity(0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            link,
            style: const TextStyle(
              color: KawAIColors.deepTeal,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => _openLink(context),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Open'),
              ),
              OutlinedButton.icon(
                onPressed: () => _copyLink(context),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
