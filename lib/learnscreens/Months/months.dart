import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _MonthLesson {
  final String title;
  final String assetPath;

  const _MonthLesson({
    required this.title,
    required this.assetPath,
  });
}

const List<_MonthLesson> _monthLessons = [
  _MonthLesson(
    title: 'January',
    assetPath: 'lib/learnscreens/Months/videos/JANUARY.webp',
  ),
  _MonthLesson(
    title: 'February',
    assetPath: 'lib/learnscreens/Months/videos/FEBRUARY.webp',
  ),
  _MonthLesson(
    title: 'March',
    assetPath: 'lib/learnscreens/Months/videos/MARCH.webp',
  ),
  _MonthLesson(
    title: 'April',
    assetPath: 'lib/learnscreens/Months/videos/APRIL.webp',
  ),
  _MonthLesson(
    title: 'May',
    assetPath: 'lib/learnscreens/Months/videos/MAY.webp',
  ),
  _MonthLesson(
    title: 'June',
    assetPath: 'lib/learnscreens/Months/videos/JUNE.webp',
  ),
  _MonthLesson(
    title: 'July',
    assetPath: 'lib/learnscreens/Months/videos/JULY.webp',
  ),
  _MonthLesson(
    title: 'August',
    assetPath: 'lib/learnscreens/Months/videos/AUGUST.webp',
  ),
  _MonthLesson(
    title: 'September',
    assetPath: 'lib/learnscreens/Months/videos/SEPTEMBER.webp',
  ),
  _MonthLesson(
    title: 'October',
    assetPath: 'lib/learnscreens/Months/videos/OCTOBER.webp',
  ),
  _MonthLesson(
    title: 'November',
    assetPath: 'lib/learnscreens/Months/videos/NOVEMBER.webp',
  ),
  _MonthLesson(
    title: 'December',
    assetPath: 'lib/learnscreens/Months/videos/DECEMBER_.webp',
  ),
];

class MonthsScreen extends StatefulWidget {
  const MonthsScreen({super.key});

  @override
  State<MonthsScreen> createState() => _MonthsScreenState();
}

class _MonthsScreenState extends State<MonthsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2A2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF123D4A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'MONTHS',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: const Color(0xFF0A2A2A)),
            ),
          ),
          Positioned.fill(
            child: Container(color: Colors.white.withOpacity(0.32)),
          ),
          ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            itemCount: _monthLessons.length,
            itemBuilder: (context, index) {
              final lesson = _monthLessons[index];

              return Padding(
                padding: const EdgeInsets.only(bottom: 14.0),
                child: Material(
                  color: const Color(0xFF123D4A),
                  borderRadius: BorderRadius.circular(20),
                  elevation: 8,
                  shadowColor: Colors.black.withOpacity(0.4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              MonthDetailScreen(initialIndex: index),
                        ),
                      );
                    },
                    child: Container(
                      height: 80,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              lesson.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: Colors.white,
                            size: 28,
                          ),
                        ],
                      ),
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
}

class MonthDetailScreen extends StatefulWidget {
  final int initialIndex;

  const MonthDetailScreen({super.key, required this.initialIndex});

  @override
  State<MonthDetailScreen> createState() => _MonthDetailScreenState();
}

class _MonthDetailScreenState extends State<MonthDetailScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, _monthLessons.length - 1).toInt();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPrevious() {
    if (_currentIndex == 0) return;
    _pageController.previousPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  void _goToNext() {
    if (_currentIndex == _monthLessons.length - 1) return;
    _pageController.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _monthLessons[_currentIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF0A2A2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF123D4A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          lesson.title.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: const Color(0xFF0A2A2A)),
            ),
          ),
          Positioned.fill(
            child: Container(color: Colors.white.withOpacity(0.32)),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E3A3A),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.28),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _monthLessons.length,
                          onPageChanged: (index) {
                            setState(() {
                              _currentIndex = index;
                            });
                          },
                          itemBuilder: (context, index) {
                            final pageLesson = _monthLessons[index];

                            return Padding(
                              padding: const EdgeInsets.all(20),
                              child: SizedBox.expand(
                                child: _MonthAssetView(
                                  assetPath: pageLesson.assetPath,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    lesson.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_currentIndex + 1} of ${_monthLessons.length}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _LessonNavButton(
                          icon: Icons.chevron_left,
                          label: 'Previous',
                          onPressed: _currentIndex == 0 ? null : _goToPrevious,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _LessonNavButton(
                          icon: Icons.chevron_right,
                          label: 'Next',
                          onPressed: _currentIndex == _monthLessons.length - 1
                              ? null
                              : _goToNext,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Use the buttons or swipe left/right',
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthAssetView extends StatelessWidget {
  final String assetPath;

  const _MonthAssetView({required this.assetPath});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ByteData>(
      future: rootBundle.load(assetPath),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return _MonthAssetError(assetPath: assetPath);
        }

        final bytes = snapshot.data!.buffer.asUint8List();
        return Image.memory(
          bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _MonthAssetError(assetPath: assetPath),
        );
      },
    );
  }
}

class _MonthAssetError extends StatelessWidget {
  final String assetPath;

  const _MonthAssetError({required this.assetPath});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error,
            color: Colors.red,
            size: 60,
          ),
          const SizedBox(height: 16),
          Text(
            'Failed to load: $assetPath',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _LessonNavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const _LessonNavButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;

    return Material(
      color: isEnabled ? const Color(0xFF123D4A) : Colors.white12,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 56,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 28),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
