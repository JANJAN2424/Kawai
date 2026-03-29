import 'package:flutter/material.dart';

class AboutDevelopersPage extends StatelessWidget {
  const AboutDevelopersPage({super.key});

  static const Color _brandGreen = Color(0xFF00782B);
  static const Color _cardGreen = Color(0xFF008A31);
  static const Color _avatarGreen = Color(0xFF57E388);

  static const List<_DeveloperProfile> _developers = [
    _DeveloperProfile(
      name: 'Justin Montenegro',
      email: 'jmontenegro@nemsu.edu.ph',
      roles: [
        'Project Manager',
        '\n Lead UI/UX Designer',
        '\n Quality Assurance Specialist',
      ],
      imagePath: 'assets/profiles/Justin Montenegro.jpg',
    ),
    _DeveloperProfile(
      name: 'Abigail E. Salimpuran',
      email: 'aesalimpuran@nemsu.edu.ph',
      roles: [
        'Documentation Lead',
        '\n Data Gatherer',
      ],
      imagePath: 'assets/profiles/Abigail E. Salimpuran.jpg',
    ),
    _DeveloperProfile(
      name: 'Jason E. Diaz',
      email: 'jediaz@nemsu.edu.ph',
      roles: [
        'Mobile Application Developer',
        '\n Documentation Assistant',
      ],
      imagePath: 'assets/profiles/Jason E. Diaz.jpg',
    ),
    _DeveloperProfile(
      name: 'Reymond Roger A. Bagnol',
      email: 'rrbagnol@nemsu.edu.ph',
      roles: [
        'Model Training Specialist',
      ],
      imagePath: 'assets/profiles/Reymond Roger A. Bagnol.jpg',
    ),
    _DeveloperProfile(
      name: 'Edgardo S. Patrimonio Jr',
      email: 'espatrimoniojr@nemsu.edu.ph',
      roles: [
        'Mobile Application Developer',
        '\n Model Training Specialist',
      ],
      imagePath: 'assets/profiles/Edgardo S. Patrimonio Jr.jpg',
    ),
  ];

  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
    }
    if (parts.isEmpty) {
      return 'KA';
    }
    return parts.first.substring(0, parts.first.length.clamp(0, 2)).toUpperCase();
  }

  Widget _buildAvatar(_DeveloperProfile developer) {
    return Container(
      width: 96,
      height: 96,
      decoration: const BoxDecoration(
        color: _avatarGreen,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: Image.asset(
          developer.imagePath,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return Center(
              child: Text(
                _getInitials(developer.name),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDeveloperCard(_DeveloperProfile developer) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: _cardGreen,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            developer.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            developer.email,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFD5F3DE),
              fontSize: 11,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          _buildAvatar(developer),
          const SizedBox(height: 14),
          Text(
            developer.roles.join(', '),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 76,
              decoration: const BoxDecoration(
                color: _brandGreen,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                  const Expanded(
                    child: Text(
                      'About the Developers',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  4,
                  16,
                  4,
                  MediaQuery.of(context).padding.bottom + 18,
                ),
                itemCount: _developers.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  return _buildDeveloperCard(_developers[index]);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeveloperProfile {
  const _DeveloperProfile({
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
