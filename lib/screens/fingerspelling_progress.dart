import 'package:flutter/material.dart';
import 'package:kamai/services/firebase_service.dart';

class FingerspellingProgressScreen extends StatefulWidget {
  const FingerspellingProgressScreen({super.key});

  @override
  State<FingerspellingProgressScreen> createState() =>
      _FingerspellingProgressScreenState();
}

class _FingerspellingProgressScreenState
    extends State<FingerspellingProgressScreen> {
  final FirebaseService _firebaseService = FirebaseService();

  late Future<Map<String, dynamic>?> _progressFuture;
  late Future<Map<String, dynamic>?> _statsFuture;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _progressFuture = _firebaseService.getUserProgress();
    _statsFuture = _firebaseService.getGameStatistics();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background
          Positioned.fill(
            child: Image.asset(
              'assets/bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: Colors.grey[100]),
            ),
          ),

          Positioned.fill(
            child: Container(
              color: Colors.white.withOpacity(0.40),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Header
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Color(0xFF00782B),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(20),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: const Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const Expanded(
                        child: Center(
                          child: Text(
                            'Your Progress',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 26),
                    ],
                  ),
                ),

                Expanded(
                  child: FutureBuilder<Map<String, dynamic>?>(
                    future: _progressFuture,
                    builder: (context, progressSnapshot) {
                      return FutureBuilder<Map<String, dynamic>?>(
                        future: _statsFuture,
                        builder: (context, statsSnapshot) {
                          if (progressSnapshot.connectionState ==
                              ConnectionState.waiting ||
                              statsSnapshot.connectionState ==
                                  ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF00782B),
                              ),
                            );
                          }

                          final progress = progressSnapshot.data;
                          final stats = statsSnapshot.data;

                          if (progress == null || stats == null) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.sports_score_outlined,
                                    size: 60,
                                    color: Color(0xFF00782B),
                                  ),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'No games played yet',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF00782B),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Play your first game to see progress',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          final level = (progress['level'] ?? 1) as int;
                          final totalXP = (progress['totalXP'] ?? 0) as int;
                          final nextLevelXP = (level + 1) * 500;
                          final xpProgress = totalXP / nextLevelXP;

                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Level Card
                                Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        const Color(0xFF00782B),
                                        const Color(0xFF005C20),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF00782B)
                                            .withOpacity(0.3),
                                        blurRadius: 10,
                                        offset: const Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    children: [
                                      const Text(
                                        'Current Level',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Colors.white70,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        '$level',
                                        style: const TextStyle(
                                          fontSize: 48,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      // XP Progress Bar
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              const Text(
                                                'XP to next level',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white70,
                                                ),
                                              ),
                                              Text(
                                                '$totalXP / $nextLevelXP',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            child: LinearProgressIndicator(
                                              value: xpProgress.clamp(0.0, 1.0),
                                              minHeight: 10,
                                              backgroundColor:
                                                  Colors.white.withOpacity(0.2),
                                              valueColor:
                                                  const AlwaysStoppedAnimation<
                                                      Color>(Colors.amber),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 24),

                                // Stats Grid
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildStatCard(
                                        title: 'Games Played',
                                        value: (stats['totalGames'] ?? 0)
                                            .toString(),
                                        icon: Icons.sports_score,
                                        color: const Color(0xFF2B8A8A),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildStatCard(
                                        title: 'Total Score',
                                        value: (stats['totalScore'] ?? 0)
                                            .toString(),
                                        icon: Icons.star,
                                        color: const Color(0xFFFFC107),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 12),

                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildStatCard(
                                        title: 'Current Streak',
                                        value: (stats['currentStreak'] ?? 0)
                                            .toString(),
                                        icon: Icons.local_fire_department,
                                        color: const Color(0xFFE53935),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildStatCard(
                                        title: 'Longest Streak',
                                        value: (stats['longestStreak'] ?? 0)
                                            .toString(),
                                        icon: Icons.trending_up,
                                        color: const Color(0xFF4CAF50),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 24),

                                // Accuracy Section
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.95),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Accuracy Stats',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF00782B),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _buildAccuracyStat(
                                        label: 'Average Accuracy',
                                        value:
                                            '${((stats['averageAccuracy'] ?? 0) as double).toStringAsFixed(1)}%',
                                        color: const Color(0xFF2B8A8A),
                                      ),
                                      const SizedBox(height: 12),
                                      _buildAccuracyStat(
                                        label: 'Best Accuracy',
                                        value:
                                            '${((stats['bestAccuracy'] ?? 0) as double).toStringAsFixed(1)}%',
                                        color: const Color(0xFF4CAF50),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 24),

                                // Difficulty Distribution
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.95),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Difficulty Breakdown',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF00782B),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _buildDifficultyBar(
                                        label: 'Easy',
                                        games: (stats['easyGames'] ?? 0) as int,
                                        color: const Color(0xFF4CAF50),
                                      ),
                                      const SizedBox(height: 12),
                                      _buildDifficultyBar(
                                        label: 'Medium',
                                        games:
                                            (stats['mediumGames'] ?? 0) as int,
                                        color: const Color(0xFFFFC107),
                                      ),
                                      const SizedBox(height: 12),
                                      _buildDifficultyBar(
                                        label: 'Hard',
                                        games: (stats['hardGames'] ?? 0) as int,
                                        color: const Color(0xFFE53935),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 24),

                                // Badges
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.95),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'Badges Earned',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF00782B),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFC107)
                                                  .withOpacity(0.2),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              '${stats['badges'] ?? 0} / 8',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFFFFC107),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 12,
                                        children: _buildBadgeList(
                                          stats['totalGames'] ?? 0,
                                          stats['longestStreak'] ?? 0,
                                          stats['totalXP'] ?? 0,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 30),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccuracyStat({
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildDifficultyBar({
    required String label,
    required int games,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[700],
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '$games games',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: games > 0 ? (games / 50).clamp(0.0, 1.0) : 0,
            minHeight: 8,
            backgroundColor: Colors.grey[300],
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBadgeList(int totalGames, int longestStreak, int totalXP) {
    final badges = [
      {
        'name': 'First Game',
        'emoji': '🎮',
        'earned': totalGames >= 1,
      },
      {
        'name': '10 Games',
        'emoji': '🔟',
        'earned': totalGames >= 10,
      },
      {
        'name': '50 Games',
        'emoji': '⭐',
        'earned': totalGames >= 50,
      },
      {
        'name': '100 Games',
        'emoji': '👑',
        'earned': totalGames >= 100,
      },
      {
        'name': '7-Day Streak',
        'emoji': '🔥',
        'earned': longestStreak >= 7,
      },
      {
        'name': '30-Day Streak',
        'emoji': '🏆',
        'earned': longestStreak >= 30,
      },
      {
        'name': '1000 XP',
        'emoji': '💎',
        'earned': totalXP >= 1000,
      },
      {
        'name': '5000 XP',
        'emoji': '👑',
        'earned': totalXP >= 5000,
      },
    ];

    return badges.map((badge) {
      return Tooltip(
        message: badge['name'] as String,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: (badge['earned'] as bool)
                ? Colors.amber.withOpacity(0.2)
                : Colors.grey.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: (badge['earned'] as bool)
                  ? Colors.amber
                  : Colors.grey.withOpacity(0.3),
              width: 2,
            ),
          ),
          child: Center(
            child: Opacity(
              opacity: (badge['earned'] as bool) ? 1.0 : 0.3,
              child: Text(
                badge['emoji'] as String,
                style: const TextStyle(
                  fontSize: 24,
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();
  }
}
