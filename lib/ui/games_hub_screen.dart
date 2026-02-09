import 'package:flutter/material.dart';
import 'package:read_story/widgets/corner_blob.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import 'varna_vichchhed_screen.dart';
import 'varn_vinyas_game_screen.dart';
import 'word_scramble_game_screen.dart';

class GamesHubScreen extends StatelessWidget {
  const GamesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primaryColor = AppDesign.primaryPurple;

    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: primaryColor,
        child: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: AppDesign.buildModernHeader(
                    title: l10n?.game ?? 'Games',
                    subtitle: 'Play & Learn',
                    accentColor: primaryColor,
                    icon: Icons.games_rounded,
                  ),
                ),
              ),

              // Game List
              SliverPadding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _GameCard(
                      title: l10n?.gameWordScramble ?? 'Word Scramble',
                      description: 'Unscramble words to practice spelling.',
                      icon: Icons.sort_by_alpha_rounded,
                      color: AppDesign.primaryPurple,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const WordScrambleGameScreen(),
                          ),
                        );
                      },
                    ),
                    // const SizedBox(height: 20),
                    // _GameCard(
                    //   title: 'Varna Practice',
                    //   description: 'Learn and practice characters.',
                    //   icon: Icons.school_rounded,
                    //   color: AppDesign.accentOrange,
                    //   onTap: () {
                    //     Navigator.push(
                    //       context,
                    //       MaterialPageRoute(
                    //         builder: (context) => const VarnaPracticeScreen(),
                    //       ),
                    //     );
                    //   },
                    // ),
                    const SizedBox(height: 20),
                    _GameCard(
                      title: 'वर्ण-विन्यास',
                      description:
                          'Break words into varnas (स्वप्न → स् + व् + अ...)',
                      icon: Icons.auto_fix_high_rounded,
                      color: AppDesign.primaryGreen,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const VarnaVichchhedScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    _GameCard(
                      title: 'वर्ण-संयोग',
                      description:
                          'Guess the word from varnas (स् + व् + अ... → ?)',
                      icon: Icons.spellcheck_rounded,
                      color: AppDesign.accentOrange,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const VarnVinyasGameScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 100), // Bottom padding
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _GameCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.15),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              // Decorative background circle
              Positioned(
                right: -20,
                top: -20,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            color.withValues(alpha: 0.1),
                            color.withValues(alpha: 0.2),
                          ],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        color: color,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppDesign.titleSmall.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            description,
                            style: AppDesign.bodySmall.copyWith(
                              color: AppDesign.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppDesign.textTertiary.withValues(alpha: 0.5),
                      size: 28,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
