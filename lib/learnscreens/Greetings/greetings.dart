import 'package:flutter/material.dart';

class GreetingsScreen extends StatefulWidget {
  const GreetingsScreen({super.key});

  @override
  State<GreetingsScreen> createState() => _GreetingsScreenState();
}

class _GreetingsScreenState extends State<GreetingsScreen> {
  int? currentLesson;

  final List<String> lessons = [
    'Hello',
    'Good Morning',
    'Good Afternoon',
    'Good Evening',
    'Thank You',
    'You\'re Welcome',
    'Please',
    'Excuse Me',
    'What is your name?',
    'Goodbye',
  ];

  final List<String> gifFiles = [
    'hello.gif',
    'good morning.gif',
    'good afternoon.gif',
    'good evening.gif',
    'thank you.gif',
    'youre welcome.gif',
    'please.gif',
    'excuce me.gif',
    'what is your name.gif',
    'good bye.gif',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2A2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF00782B), 
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'GREETINGS',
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
              color: const Color(0xFF00782B),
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
                      builder: (_) => GreetingDetailScreen(
                        greeting: lessons[index],
                        gifFile: gifFiles[index],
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
                          ? [const Color(0xFF00782B), const Color(0xFF00782B)]
                          : [const Color(0xFF00782B), const Color(0xFF00782B)],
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

// Detail Screen with GIF display
class GreetingDetailScreen extends StatelessWidget {
  final String greeting;
  final String gifFile;

  const GreetingDetailScreen({
    super.key,
    required this.greeting,
    required this.gifFile,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2A2A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF00782B),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          greeting.toUpperCase(),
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
                child: Image.asset(
                  'lib/learnscreens/Greetings/video/$gifFile',
                  width: double.infinity,
                  height: 420,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: double.infinity,
                      height: 420,
                      color: Colors.black12,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error, color: Colors.red, size: 60),
                          const SizedBox(height: 16),
                          Text(
                            'Failed to load $greeting',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 40),
              Text(
                greeting,
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'Sign Language',
                style: TextStyle(color: Colors.white70, fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}