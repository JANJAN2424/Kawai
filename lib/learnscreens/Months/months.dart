import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

class MonthsDaysScreen extends StatefulWidget {
  const MonthsDaysScreen({super.key});

  @override
  State<MonthsDaysScreen> createState() => _MonthsDaysScreenState();
}

class _MonthsDaysScreenState extends State<MonthsDaysScreen> {
  int? currentLesson;

  final List<String> lessons = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  final List<String> imageNames = [
    'january', 'february', 'march', 'april', 'may', 'june',
    'july', 'august', 'september', 'october', 'november', 'december',
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2A2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2B8A8A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'MONTHS & DAYS',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 2),
        ),
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
        itemCount: lessons.length,
        itemBuilder: (context, index) {
          final isCurrent = currentLesson == index;

          return Padding(
            padding: const EdgeInsets.only(bottom: 14.0),
            child: Material(
              color: const Color(0xFF2B8A8A),
              borderRadius: BorderRadius.circular(20),
              elevation: 8,
              shadowColor: Colors.black.withOpacity(0.4),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  setState(() => currentLesson = index);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MonthDayDetailScreen(
                        lessonName: lessons[index],
                        imageName: imageNames[index],
                      ),
                    ),
                  );
                },
                child: Container(
                  height: 80,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isCurrent
                          ? [const Color(0xFF3AA0A0), const Color(0xFF2B8A8A)]
                          : [const Color(0xFF2B8A8A), const Color(0xFF2B8A8A)],
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          lessons[index],
                          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (isCurrent)
                        Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        ),
                      if (isCurrent) const SizedBox(width: 12),
                      const Icon(Icons.chevron_right, color: Colors.white, size: 28),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// Detail Screen with Firebase image
class MonthDayDetailScreen extends StatelessWidget {
  final String lessonName;
  final String imageName;

  const MonthDayDetailScreen({
    super.key,
    required this.lessonName,
    required this.imageName,
  });

  // UPDATE THIS WITH YOUR PROJECT ID
  static const String baseUrl = 'https://firebasestorage.googleapis.com/v0/b/kamai-6bf9b.appspot.com/o/months_days%2F';

  String get imageUrl => '$baseUrl$imageName.png?alt=media';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2A2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2B8A8A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          lessonName.toUpperCase(),
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 2),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  placeholder: (context, url) => const CircularProgressIndicator(color: Color(0xFF2B8A8A)),
                  errorWidget: (context, url, error) => Column(
                    children: [
                      const Icon(Icons.error, color: Colors.red, size: 60),
                      const SizedBox(height: 16),
                      Text('Failed to load $imageName', style: const TextStyle(color: Colors.white)),
                    ],
                  ),
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: 420,
                ),
              ),
              const SizedBox(height: 40),
              Text(
                lessonName,
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'Filipino Sign Language (FSL)',
                style: TextStyle(color: Colors.white70, fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}