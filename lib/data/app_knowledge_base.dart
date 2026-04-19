class DeveloperProfile {
  const DeveloperProfile({
    required this.name,
    required this.email,
    required this.roles,
    required this.imagePath,
  });

  final String name;
  final String email;
  final List<String> roles;
  final String imagePath;
}

class AppFeatureInfo {
  const AppFeatureInfo({
    required this.title,
    required this.summary,
    required this.workflow,
  });

  final String title;
  final String summary;
  final List<String> workflow;
}

class AppFaqItem {
  const AppFaqItem({required this.question, required this.answer});

  final String question;
  final String answer;
}

class AppKnowledgeBase {
  const AppKnowledgeBase._();

  static const String appName = 'KawAI';
  static const String alternateBranding = 'KawAI';
  static const String tagline = 'Your AI Sign Language Translator';
  static const String supportEmail = 'thesisgane@gmail.com';
  static const String purpose =
      'KawAI helps users learn, practice, and explore sign language through AI-assisted recognition, guided lessons, quizzes, and social video sharing.';
  static const String brandNote =
      'The interface uses both "KawAI" and "KawAI". Treat them as the same application branding unless the team clarifies otherwise.';
  static const String deafCommunityOverview =
      'The Deaf community includes people who use sign language and may share lived experience, culture, identity, and advocacy for accessibility. Communication preferences can vary from person to person, so KawAI should speak respectfully and avoid stereotypes.';
  static const String accessibilityImportance =
      'Accessible communication matters because deaf and hard-of-hearing users may face barriers in education, daily conversations, and access to information when sign language support is limited.';
  static const List<String> communitySupportPoints = [
    'KawAI gives learners a place to study basic sign language through lessons, quizzes, and guided practice.',
    'KawAI can help hearing family members, classmates, and community members become more confident communicating with deaf users.',
    'AI Kam and Camera Practice give users a way to practice recognition and build confidence with repeated sign exposure.',
    'KawAI Reels can encourage visibility, awareness, and community sharing around sign language content.',
    'The app is a support tool and learning aid, not a replacement for Deaf educators, interpreters, or direct community engagement.',
  ];

  static const List<DeveloperProfile> developers = [
    DeveloperProfile(
      name: 'Abigail E. Salimpuran',
      email: 'aesalimpuran@nemsu.edu.ph',
      roles: ['Documentation Lead', 'Data Gatherer'],
      imagePath: 'assets/profiles/Abigail E. Salimpuran.jpg',
    ),
    DeveloperProfile(
      name: 'Edgardo S. Patrimonio Jr',
      email: 'espatrimoniojr@nemsu.edu.ph',
      roles: [
        'Lead Mobile Application Developer',
        'Model Training Specialist',
        'Assistant UI/UX Designer',
        'Innovation Manager',
      ],
      imagePath: 'assets/profiles/Edgardo S. Patrimonio Jr.jpg',
    ),
    DeveloperProfile(
      name: 'Jason E. Diaz',
      email: 'jediaz@nemsu.edu.ph',
      roles: [
        'Mobile Application Developer',
        'Documentation Assistant',
        'Assistant UI/UX Designer',
      ],
      imagePath: 'assets/profiles/Jason E. Diaz.jpg',
    ),
    DeveloperProfile(
      name: 'Reymond Roger A. Bagnol',
      email: 'rrbagnol@nemsu.edu.ph',
      roles: ['Model Training Specialist'],
      imagePath: 'assets/profiles/Reymond Roger A. Bagnol.jpg',
    ),
    DeveloperProfile(
      name: 'Justin Montenegro',
      email: 'jmontenegro@nemsu.edu.ph',
      roles: [
        'Project Manager',
        'Lead UI/UX Designer',
        'Quality Assurance Specialist',
      ],
      imagePath: 'assets/profiles/Justin Montenegro.jpg',
    ),
  ];

  static const List<AppFeatureInfo> features = [
    AppFeatureInfo(
      title: 'Home Dashboard',
      summary:
          'The dashboard is the main starting point after sign-in. It surfaces AI Kam, KawAI Reels, Flashcards Quiz, Months, Days, Numbers Hub, Letters Lab, Colors Corner, WH Questions, and System Info.',
      workflow: [
        'Open the app and sign in to reach the dashboard.',
        'Tap one of the main cards to launch a feature.',
        'Use the bottom navigation for chat and settings.',
      ],
    ),
    AppFeatureInfo(
      title: 'AI Kam',
      summary:
          'AI Kam opens a live camera recognition experience for alphabet hand sign detection. It currently recognizes letters only and works best when one hand is centered, fully visible, and fills most of the camera view.',
      workflow: [
        'From the dashboard, tap AI Kam.',
        'Allow camera access if prompted.',
        'Show one alphabet hand sign only, keep the full hand visible, and center it in the camera.',
        'Move your hand closer so it fills most of the screen without cutting off the fingers or palm.',
        'Tap Capture and review the prediction details.',
      ],
    ),
    AppFeatureInfo(
      title: 'Flashcards Quiz / Camera Practice',
      summary:
          'Flashcards Quiz is the camera-based sign language practice flow. Users can choose difficulty, answer sign questions with the camera, and review session results.',
      workflow: [
        'From the dashboard, tap Flashcards Quiz.',
        'Choose a difficulty: Easy, Medium, or Hard.',
        'Complete the quiz and review the Quiz Summary screen.',
      ],
    ),
    AppFeatureInfo(
      title: 'Months Lessons',
      summary:
          'Months provides guided sign lessons for January through December with swipe navigation and previous or next controls.',
      workflow: [
        'From the dashboard, tap Months.',
        'Select a month to open its lesson.',
        'Swipe or use Previous and Next to review all month signs.',
      ],
    ),
    AppFeatureInfo(
      title: 'Days Lessons',
      summary:
          'Days provides guided sign lessons for the days of the week with swipe navigation and previous or next controls.',
      workflow: [
        'From the dashboard, tap Days.',
        'Select a day to open its lesson.',
        'Swipe or use Previous and Next to review all day signs.',
      ],
    ),
    AppFeatureInfo(
      title: 'Numbers Lessons',
      summary:
          'Numbers provides guided sign learning content with animated number GIFs and next or previous navigation.',
      workflow: [
        'From the dashboard, tap Numbers Hub.',
        'Browse the number signs one by one.',
        'Use the navigation controls to move between lessons.',
      ],
    ),
    AppFeatureInfo(
      title: 'Letters Lessons',
      summary:
          'Letters provides guided alphabet sign lessons with animated GIFs and sequential navigation.',
      workflow: [
        'From the dashboard, tap Letters Lab.',
        'Study the current sign animation.',
        'Use Previous and Next to move through the alphabet lessons.',
      ],
    ),
    AppFeatureInfo(
      title: 'Colors Lessons',
      summary:
          'Colors provides guided sign lessons for color words with visual lesson cards and previous or next navigation.',
      workflow: [
        'From the dashboard, tap Colors Corner.',
        'Study the current color sign.',
        'Use the lesson controls to move between color signs.',
      ],
    ),
    AppFeatureInfo(
      title: 'WH Questions',
      summary:
          'WH Questions provides guided lessons for common question words such as How, What, When, Where, Which, Who, and Why.',
      workflow: [
        'From the dashboard, tap WH Questions.',
        'Choose a question word to open its lesson.',
        'Swipe or use Previous and Next to review the WH word signs.',
      ],
    ),
    AppFeatureInfo(
      title: 'KawAI Reels',
      summary:
          'KawAI Reels is the short-form video section of the app. Users can view sign-related reels, open profiles, and record a sign when no reels are available.',
      workflow: [
        'From the dashboard, tap KawAI Reels.',
        'Browse the reels feed or open a profile.',
        'Use Record a Sign to create and share a sign video.',
      ],
    ),
    AppFeatureInfo(
      title: 'Settings',
      summary:
          'Settings contains About the Developers, Feedback and Suggestions, Edit Account Information, and Log Out. Delete My Account is intentionally not wired yet.',
      workflow: [
        'Tap the settings icon on the home screen.',
        'Choose a settings option.',
        'Use Edit Account Information to update the display name or username.',
      ],
    ),
  ];

  static const List<AppFaqItem> faqs = [
    AppFaqItem(
      question: 'What is KawAI for?',
      answer:
          'KawAI is an AI-assisted sign language learning and support app. It combines recognition, guided practice, lesson content, and community-style reels.',
    ),
    AppFaqItem(
      question: 'How do I start using the app?',
      answer:
          'On the landing page, review and accept the user agreement. Then proceed to sign in or register and open the dashboard.',
    ),
    AppFaqItem(
      question: 'How do I practice sign language in the app?',
      answer:
          'Use Flashcards Quiz for camera-based practice sessions, or browse the Months, Days, Letters, Numbers, Colors, and WH Questions lesson screens for guided examples.',
    ),
    AppFaqItem(
      question: 'How do I use AI Kam?',
      answer:
          'Open AI Kam, allow camera access, and show one alphabet hand sign at a time. AI Kam currently detects letters, so keep one hand centered, fully visible, well lit, and large enough to fill most of the camera view before tapping Capture. If the result is unclear, adjust your hand position, distance, lighting, or background and try again.',
    ),
    AppFaqItem(
      question: 'What lesson topics are available in KawAI?',
      answer:
          'KawAI currently includes guided lessons for months, days, numbers, letters, colors, and WH questions, plus Flashcards Quiz for camera-based practice.',
    ),
    AppFaqItem(
      question: 'How do I get information about the developers?',
      answer:
          'Open Settings, then tap About the Developers. The app lists each team member, contact email, and project role.',
    ),
    AppFaqItem(
      question: 'How do I send feedback?',
      answer:
          'Open Settings, tap Feedback and Suggestions, write your message, and the app will open your email app addressed to thesisgane@gmail.com.',
    ),
    AppFaqItem(
      question: 'Can I change my password in the app?',
      answer:
          'No. Edit Account Information currently supports basic account details such as name and username, but not password changes.',
    ),
    AppFaqItem(
      question: 'How can KawAI help the deaf community?',
      answer:
          'KawAI can support sign language awareness, guided practice, and accessibility-focused learning. It can help users build familiarity with signs while encouraging more inclusive communication with deaf and hard-of-hearing people.',
    ),
    AppFaqItem(
      question: 'Can KawAI replace interpreters or Deaf teachers?',
      answer:
          'No. KawAI is a learning and support app. It can assist with practice and awareness, but it should not replace Deaf educators, interpreters, or real-world communication support when those are needed.',
    ),
    AppFaqItem(
      question: 'Why is sign language accessibility important?',
      answer:
          'Sign language accessibility helps reduce communication barriers, supports inclusion, and gives more people a way to participate in learning, conversation, and community life.',
    ),
  ];

  static const List<String> starterPrompts = [
    'How do I use AI Kam?',
    'How do I use Flashcards Quiz?',
    'Where can I learn months and days?',
    'Where can I study WH questions?',
    'Who developed KawAI?',
    'How do I send feedback?',
    'How can KawAI help the Deaf community?',
  ];

  static String buildKnowledgeContext() {
    final buffer = StringBuffer()
      ..writeln('App Name: $appName')
      ..writeln('Alternate Branding: $alternateBranding')
      ..writeln('Tagline: $tagline')
      ..writeln('Purpose: $purpose')
      ..writeln('Brand Note: $brandNote')
      ..writeln('Deaf Community Overview: $deafCommunityOverview')
      ..writeln('Accessibility Importance: $accessibilityImportance')
      ..writeln(
        'General Workflow: Users review the user agreement, sign in, land on the home dashboard, choose a feature, and use settings for account and support tasks.',
      )
      ..writeln(
        'Feature Alias Note: The dashboard card labeled Flashcards Quiz opens the camera-based practice flow also described as Camera Practice.',
      )
      ..writeln(
        'User Agreement Note: The app asks users to use it responsibly and states that it supports learning and communication but does not replace professional advice.',
      )
      ..writeln(
        'Settings Notes: Feedback opens the device email app. Delete My Account is shown but intentionally not connected. Edit Account Information updates name and username only.',
      )
      ..writeln('Support Email: $supportEmail')
      ..writeln()
      ..writeln('How KawAI Can Help:')
      ..writeln(communitySupportPoints.map((point) => '- $point').join('\n'))
      ..writeln()
      ..writeln('Features:');

    for (final feature in features) {
      buffer
        ..writeln('- ${feature.title}: ${feature.summary}')
        ..writeln('  Workflow: ${feature.workflow.join(' ')}');
    }

    buffer
      ..writeln()
      ..writeln('Developers:');

    for (final developer in developers) {
      buffer.writeln(
        '- ${developer.name}: ${developer.roles.join(', ')}. Email: ${developer.email}.',
      );
    }

    buffer
      ..writeln()
      ..writeln('FAQs:');

    for (final faq in faqs) {
      buffer.writeln('- Q: ${faq.question} A: ${faq.answer}');
    }

    return buffer.toString().trim();
  }

  static String buildSystemInstruction() {
    return '''
You are KawAI Assistant, the in-app chatbot for KawAI.
Answer questions about the app's features, workflows, lesson topics such as months, days, colors, and WH questions, the developer team, the Deaf community, accessibility, and how the app can help.
Base your answers on the knowledge below and the current conversation.
Be concise, practical, and friendly.
If the user asks for steps, give clear step-by-step guidance.
When the user asks about the Deaf community, respond respectfully, avoid stereotypes, and acknowledge that communication needs differ by person.
If the answer is not in the knowledge base, say that directly instead of inventing details.
If the user asks for something unrelated to KawAI, briefly explain that you are focused on KawAI support and redirect to app-related help.

Knowledge Base:
${buildKnowledgeContext()}
''';
  }
}
