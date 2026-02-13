import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:typed_data';

class LettersScreen extends StatefulWidget {
  const LettersScreen({super.key});

  @override
  State<LettersScreen> createState() => _LettersScreenState();
}

class _LettersScreenState extends State<LettersScreen> {
  int? currentLesson;

  final List<String> lessons = [
    'Letter A', 'Letter B', 'Letter C', 'Letter D', 'Letter E',
    'Letter F', 'Letter G', 'Letter H', 'Letter I', 'Letter J',
    'Letter K', 'Letter L', 'Letter M', 'Letter N', 'Letter O',
    'Letter P', 'Letter Q', 'Letter R', 'Letter S', 'Letter T',
    'Letter U', 'Letter V', 'Letter W', 'Letter X', 'Letter Y', 'Letter Z',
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
          'LETTERS',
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
                      builder: (_) => LetterDetailScreen(
                        letter: String.fromCharCode(65 + index), // A=65, B=66, etc.
                        lessonName: lessons[index],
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

class LetterDetailScreen extends StatefulWidget {
  final String letter;
  final String lessonName;

  const LetterDetailScreen({
    super.key,
    required this.letter,
    required this.lessonName,
  });

  @override
  State<LetterDetailScreen> createState() => _LetterDetailScreenState();
}

class _LetterDetailScreenState extends State<LetterDetailScreen> {
  Uint8List? imageBytes;
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadImage();
  }

  Future<void> loadImage() async {
    try {
      String path;
      if (widget.letter == 'J' || widget.letter == 'Z') {
        path = 'lib/learnscreens/Letters/videos/${widget.letter}.gif';
      } else {
        path = 'lib/learnscreens/Letters/alphabets/${widget.letter}.png';
      }

      final ByteData data = await rootBundle.load(path);
      setState(() {
        imageBytes = data.buffer.asUint8List();
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        errorMessage = 'Failed to load: ${widget.letter}';
        isLoading = false;
      });
    }
  }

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
          widget.lessonName.toUpperCase(),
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
                child: isLoading
                    ? const CircularProgressIndicator(color: Color(0xFF2B8A8A))
                    : errorMessage != null
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error, color: Colors.red, size: 60),
                              const SizedBox(height: 16),
                              Text(
                                errorMessage!,
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          )
                        : Image.memory(
                            imageBytes!,
                            fit: BoxFit.contain,
                            width: double.infinity,
                            height: 420,
                          ),
              ),
              const SizedBox(height: 40),
              Text(
                widget.lessonName,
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