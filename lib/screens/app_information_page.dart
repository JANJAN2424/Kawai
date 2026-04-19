import 'package:flutter/material.dart';
import 'package:kamai/data/app_knowledge_base.dart';
import 'package:kamai/theme/kawai_theme.dart';

class AppInformationPage extends StatelessWidget {
  const AppInformationPage({super.key});

  static const Color _brandPrimary = KawAIColors.deepTeal;
  static const Color _brandSecondary = KawAIColors.oceanTeal;
  static const Color _brandAccent = KawAIColors.gold;
  static const Color _brandAccentSoft = KawAIColors.softGold;
  static const Color _brandSurface = KawAIColors.cream;
  static const Color _brandSurfaceAlt = KawAIColors.mist;
  static const Color _brandSurfaceMuted = KawAIColors.mint;
  static const Color _brandText = KawAIColors.ink;
  static const Color _brandTextMuted = KawAIColors.mutedInk;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _brandSurfaceAlt,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_brandSurfaceAlt, Colors.white, _brandSurface],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Positioned(
            top: 120,
            right: -46,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                color: _brandAccentSoft.withOpacity(0.16),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            top: 360,
            left: -42,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                color: _brandSurfaceMuted.withOpacity(0.82),
                shape: BoxShape.circle,
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_brandPrimary, _brandSecondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(28),
                      bottomRight: Radius.circular(28),
                    ),
                    boxShadow: KawAIShadows.soft,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 12, 18, 20),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                        ),
                        const Expanded(
                          child: Column(
                            children: [
                              Text(
                                'About KawAI',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'What the app does and how it helps',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _brandAccentSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _InfoHeroCard(),
                        const SizedBox(height: 16),
                        _SectionCard(
                          title: 'Purpose',
                          icon: Icons.lightbulb_outline_rounded,
                          child: Text(
                            AppKnowledgeBase.purpose,
                            style: _bodyStyle,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: 'Who KawAI Helps',
                          icon: Icons.accessibility_new_rounded,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppKnowledgeBase.deafCommunityOverview,
                                style: _bodyStyle,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                AppKnowledgeBase.accessibilityImportance,
                                style: _bodyStyle,
                              ),
                              const SizedBox(height: 14),
                              for (final point
                                  in AppKnowledgeBase.communitySupportPoints)
                                _BulletPoint(text: point),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: 'Core Features',
                          icon: Icons.widgets_outlined,
                          child: Column(
                            children: [
                              for (final feature in AppKnowledgeBase.features)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _FeatureTile(feature: feature),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: 'Getting Started',
                          icon: Icons.route_outlined,
                          child: const Column(
                            children: [
                              _BulletPoint(
                                text:
                                    'Sign in to open the home dashboard and choose a feature.',
                              ),
                              _BulletPoint(
                                text:
                                    'Use AI Kam and Flashcards Quiz for camera-based sign practice.',
                              ),
                              _BulletPoint(
                                text:
                                    'Browse Months, Days, Letters, Numbers, Colors, and WH Questions for guided lessons.',
                              ),
                              _BulletPoint(
                                text:
                                    'Use KawAI Reels for short-form sign content and community sharing.',
                              ),
                              _BulletPoint(
                                text:
                                    'Open Settings for developer details, feedback, and account updates.',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: 'Support',
                          icon: Icons.mail_outline_rounded,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'For questions or feedback, contact ${AppKnowledgeBase.supportEmail}.',
                                style: _bodyStyle,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'KawAI is a learning and support tool. It does not replace Deaf educators, interpreters, or professional advice when those are needed.',
                                style: _bodyStyle,
                              ),
                            ],
                          ),
                        ),
                      ],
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

  static const TextStyle _bodyStyle = TextStyle(
    fontSize: 13,
    height: 1.5,
    color: _brandTextMuted,
  );
}

class _InfoHeroCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppInformationPage._brandAccentSoft.withOpacity(0.65),
        ),
        boxShadow: KawAIShadows.soft,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppInformationPage._brandSurfaceMuted,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.sign_language_rounded,
              color: AppInformationPage._brandPrimary,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppKnowledgeBase.appName,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppInformationPage._brandText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppKnowledgeBase.tagline,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppInformationPage._brandAccent,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'KawAI combines AI-assisted alphabet sign recognition, guided lessons for months, days, letters, numbers, colors, and WH questions, quiz practice, and reels to support sign language learning and accessibility.',
                  style: AppInformationPage._bodyStyle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppInformationPage._brandAccentSoft.withOpacity(0.6),
        ),
        boxShadow: KawAIShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppInformationPage._brandPrimary, size: 20),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppInformationPage._brandText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.feature});

  final AppFeatureInfo feature;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppInformationPage._brandSurfaceAlt.withOpacity(0.86),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppInformationPage._brandAccentSoft.withOpacity(0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            feature.title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppInformationPage._brandText,
            ),
          ),
          const SizedBox(height: 6),
          Text(feature.summary, style: AppInformationPage._bodyStyle),
        ],
      ),
    );
  }
}

class _BulletPoint extends StatelessWidget {
  const _BulletPoint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6),
            decoration: const BoxDecoration(
              color: AppInformationPage._brandAccent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppInformationPage._bodyStyle)),
        ],
      ),
    );
  }
}
