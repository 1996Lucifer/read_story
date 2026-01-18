import 'package:flutter/material.dart';
import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../models/reading_mode.dart';
import '../services/auth_service.dart';
import '../services/language_service.dart';
import '../services/preferences_service.dart';
import '../services/user_stats_service.dart';
import 'login_screen.dart';
import 'tutorial_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final PreferencesService _prefs = PreferencesService();
  final LanguageService _languageService = LanguageService();
  final AuthService _authService = AuthService();
  final UserStatsService _userStatsService = UserStatsService();

  ReadingMode _readingMode = ReadingMode.sentence;
  int _totalWordsRead = 0;
  int _totalStoriesCompleted = 0;
  int _streakDays = 0;
  bool _isLoading = true;
  String _currentLanguage = 'hi'; // Default to Hindi

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final mode = await _prefs.getReadingMode();
    final wordsRead = await _prefs.getTotalWordsRead();
    final storiesCompleted = await _prefs.getTotalStoriesCompleted();
    final streak = await _prefs.getStreakDays();
    final locale = await _languageService.loadSavedLanguage();

    setState(() {
      _readingMode = mode;
      _totalWordsRead = wordsRead;
      _totalStoriesCompleted = storiesCompleted;
      _streakDays = streak;
      _currentLanguage = locale.languageCode;
      _isLoading = false;
    });
  }

  Future<void> _updateReadingMode(ReadingMode mode) async {
    await _prefs.setReadingMode(mode);
    // Sync to Firestore
    await _userStatsService.updateReadingMode(mode.name);
    setState(() {
      _readingMode = mode;
    });
  }

  Future<void> _changeLanguage(String languageCode) async {
    await _languageService.changeLanguage(languageCode);
    // Sync to Firestore
    await _userStatsService.updateLanguage(languageCode);
    setState(() {
      _currentLanguage = languageCode;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppDesign.backgroundGradient,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), // Bottom padding for bottom nav
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Text(
                    l10n.settings,
                    style: AppDesign.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.customizeReading,
                    style: AppDesign.bodyMedium,
                  ),
                  const SizedBox(height: 32),

                  // Rewards Section
                  _buildSectionHeader(l10n.yourAchievements, Icons.emoji_events),
                  const SizedBox(height: 16),
                  _buildRewardsGrid(l10n),
                  const SizedBox(height: 32),

                  // Language Section
                  _buildSectionHeader(l10n.language, Icons.language),
                  const SizedBox(height: 16),
                  _buildLanguageCard(l10n),
                  const SizedBox(height: 32),

                  // Reading Mode Section
                  _buildSectionHeader(l10n.readingSettings, Icons.settings),
                  const SizedBox(height: 16),
                  _buildReadingModeCard(l10n),
                  const SizedBox(height: 32),

                  // Tutorial Section
                  _buildSectionHeader(l10n.viewTutorial, Icons.school),
                  const SizedBox(height: 16),
                  _buildTutorialCard(l10n),
                  const SizedBox(height: 32),

                  // Account Section
                  _buildSectionHeader('Account', Icons.person),
                  const SizedBox(height: 16),
                  _buildAccountCard(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return AppDesign.buildSectionHeader(title, icon);
  }

  Widget _buildRewardsGrid(AppLocalizations l10n) {
    return AppDesign.buildCard(
      child: Padding(
        padding: const EdgeInsets.all(0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildRewardCard(
                    icon: Icons.local_fire_department,
                    iconColor: const Color(0xFFEF4444),
                    iconBgColor: const Color(0xFFFEE2E2),
                    label: l10n.dayStreak,
                    value: '$_streakDays',
                    subtitle: l10n.days,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildRewardCard(
                    icon: Icons.auto_stories,
                    iconColor: const Color(0xFF8B5CF6),
                    iconBgColor: const Color(0xFFF3E8FF),
                    label: l10n.stories,
                    value: '$_totalStoriesCompleted',
                    subtitle: l10n.completed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildRewardCard(
              icon: Icons.text_fields,
              iconColor: const Color(0xFF10B981),
              iconBgColor: const Color(0xFFD1FAE5),
              label: l10n.wordsRead,
              value: '$_totalWordsRead',
              subtitle: l10n.totalWords,
              fullWidth: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRewardCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String label,
    required String value,
    required String subtitle,
    bool fullWidth = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFF8FAFC),
            iconBgColor.withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: iconBgColor.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: iconBgColor.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: fullWidth
          ? Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [iconBgColor, iconColor.withValues(alpha: 0.6)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: iconColor.withValues(alpha: 0.4),
                        blurRadius: 8,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          TweenAnimationBuilder<int>(
                            tween: IntTween(begin: 0, end: int.tryParse(value) ?? 0),
                            duration: const Duration(milliseconds: 1200),
                            builder: (context, count, child) {
                              return Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: iconColor,
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 6),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              subtitle,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [iconBgColor, iconColor.withValues(alpha: 0.6)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: iconColor.withValues(alpha: 0.4),
                        blurRadius: 8,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(height: 12),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: int.tryParse(value) ?? 0),
                  duration: const Duration(milliseconds: 1200),
                  builder: (context, count, child) {
                    return Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: iconColor,
                      ),
                    );
                  },
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildLanguageCard(AppLocalizations l10n) {
    return AppDesign.buildCard(
      child: Padding(
        padding: const EdgeInsets.all(0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.language,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.chooseLanguage,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 20),
            _buildLanguageOption(
              languageCode: 'hi',
              title: 'हिंदी (Hindi)',
              icon: Icons.language,
              isSelected: _currentLanguage == 'hi',
            ),
            const SizedBox(height: 12),
            _buildLanguageOption(
              languageCode: 'sa',
              title: 'संस्कृतम् (Sanskrit)',
              icon: Icons.language,
              isSelected: _currentLanguage == 'sa',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReadingModeCard(AppLocalizations l10n) {
    return AppDesign.buildCard(
      child: Padding(
        padding: const EdgeInsets.all(0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.readingMode,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.chooseTutorMode,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 20),
            _buildModeOption(
              mode: ReadingMode.sentence,
              title: l10n.sentenceModeCurrent,
              description: l10n.sentenceModeDesc,
              icon: Icons.view_stream,
              isSelected: _readingMode == ReadingMode.sentence,
            ),
            const SizedBox(height: 12),
            _buildModeOption(
              mode: ReadingMode.word,
              title: l10n.wordModeClassic,
              description: l10n.wordModeDesc,
              icon: Icons.text_fields,
              isSelected: _readingMode == ReadingMode.word,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption({
    required String languageCode,
    required String title,
    required IconData icon,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () => _changeLanguage(languageCode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppDesign.primaryPurple.withValues(alpha: 0.15),
                    AppDesign.primaryPurple.withValues(alpha: 0.08),
                  ],
                )
              : const LinearGradient(
                  colors: [
                    Color(0xFFF8FAFC),
                    Color(0xFFF8FAFC),
                  ],
                ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
            width: 2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppDesign.primaryPurple.withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                    spreadRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : const Color(0xFF64748B),
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? AppDesign.primaryPurple : AppDesign.textPrimary,
                ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: AppDesign.primaryPurple,
                size: 24,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeOption({
    required ReadingMode mode,
    required String title,
    required String description,
    required IconData icon,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () => _updateReadingMode(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppDesign.primaryPurple.withValues(alpha: 0.15),
                    AppDesign.primaryPurple.withValues(alpha: 0.08),
                  ],
                )
              : const LinearGradient(
                  colors: [
                    Color(0xFFF8FAFC),
                    Color(0xFFF8FAFC),
                  ],
                ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
            width: 2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppDesign.primaryPurple.withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                    spreadRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : const Color(0xFF64748B),
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? AppDesign.primaryPurple : AppDesign.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: AppDesign.primaryPurple,
                size: 24,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTutorialCard(AppLocalizations l10n) {
    return AppDesign.buildCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const TutorialScreen(),
              ),
            );
          },
          borderRadius: BorderRadius.circular(24),
          splashColor: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
          highlightColor: const Color(0xFF8B5CF6).withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF8B5CF6),
                        Color(0xFF7C3AED),
                      ],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.school,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.viewTutorial,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.tutorialStep1Desc,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios,
                    color: Color(0xFF8B5CF6),
                    size: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountCard() {
    final user = _authService.currentUser;

    return AppDesign.buildCard(
      child: Column(
        children: [
          // User info row
          Row(
            children: [
              // Profile photo
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppDesign.purpleGradient(),
                  boxShadow: [
                    BoxShadow(
                      color: AppDesign.primaryPurple.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: user?.photoURL != null
                      ? Image.network(
                          user!.photoURL!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.person,
                              color: Colors.white,
                              size: 28,
                            );
                          },
                        )
                      : const Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 28,
                        ),
                ),
              ),
              const SizedBox(width: 16),
              // Name and email
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayName ?? 'User',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppDesign.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user?.email ?? '',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppDesign.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Logout button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _handleLogout,
              icon: const Icon(Icons.logout, size: 20),
              label: const Text('Sign Out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppDesign.accentRed,
                side: BorderSide(
                  color: AppDesign.accentRed.withValues(alpha: 0.5),
                  width: 1.5,
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleLogout() async {
    // Sync stats before logout
    await _userStatsService.syncStatsToFirestore();

    // Sign out
    await _authService.signOut();

    if (!mounted) return;

    // Navigate to login screen
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }
}
