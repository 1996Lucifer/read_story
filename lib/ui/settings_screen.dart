import 'package:flutter/material.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../models/reading_mode.dart';
import '../services/auth_service.dart';
import '../services/language_service.dart';
import '../services/preferences_service.dart';
import '../services/user_stats_service.dart';
import '../widgets/corner_blob.dart';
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
  int _languageWordsRead = 0;
  int _languageStoriesCompleted = 0;
  int _languageStreakDays = 0;
  bool _isLoading = true;
  String _currentLanguage = 'hi';
  bool _isDeletingAccount = false;
  bool _showSyncPopup = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final mode = await _prefs.getReadingMode();
    final locale = await _languageService.loadSavedLanguage();
    final languageCode = locale.languageCode;

    // Get language-specific stats (words, stories, streaks)
    final langStats = await _userStatsService.getLanguageStats();
    final langKey = languageCode == 'sa' ? 'sanskrit' : 'hindi';
    final stats = langStats[langKey] as Map<String, dynamic>;

    final showSync = await _prefs.getShowSyncPopup();
    setState(() {
      _readingMode = mode;
      _languageWordsRead = stats['wordsRead'] ?? 0;
      _languageStoriesCompleted = stats['storiesCompleted'] ?? 0;
      _languageStreakDays = stats['streakDays'] ?? 0;
      _currentLanguage = languageCode;
      _showSyncPopup = showSync;
      _isLoading = false;
    });
  }

  Future<void> _updateReadingMode(ReadingMode mode) async {
    await _prefs.setReadingMode(mode);
    await _userStatsService.updateReadingMode(mode.name);
    setState(() {
      _readingMode = mode;
    });
  }

  Future<void> _changeLanguage(String languageCode) async {
    await _languageService.changeLanguage(languageCode);
    await _userStatsService.updateLanguage(languageCode);

    // Update language-specific stats
    final langStats = await _userStatsService.getLanguageStats();
    final langKey = languageCode == 'sa' ? 'sanskrit' : 'hindi';
    final stats = langStats[langKey] as Map<String, dynamic>;

    setState(() {
      _currentLanguage = languageCode;
      _languageWordsRead = stats['wordsRead'] ?? 0;
      _languageStoriesCompleted = stats['storiesCompleted'] ?? 0;
      _languageStreakDays = stats['streakDays'] ?? 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            color: AppDesign.primaryPurple,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 70, 20, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Text(
                    l10n.settings,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppDesign.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.customizeReading,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppDesign.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Achievements Section
                  _buildSectionHeader(
                      l10n.yourAchievements, Icons.emoji_events),
                  const SizedBox(height: 12),
                  _buildRewardsGrid(l10n),
                  const SizedBox(height: 28),

                  // Language Section
                  _buildSectionHeader(l10n.language, Icons.language),
                  const SizedBox(height: 12),
                  _buildLanguageCard(l10n),
                  const SizedBox(height: 28),

                  // Reading Mode Section
                  _buildSectionHeader(l10n.readingSettings, Icons.settings),
                  const SizedBox(height: 12),
                  _buildReadingModeCard(l10n),
                  const SizedBox(height: 12),
                  _buildSyncPopupCard(l10n),
                  const SizedBox(height: 28),

                  // Tutorial Section
                  _buildSectionHeader(l10n.viewTutorial, Icons.school),
                  const SizedBox(height: 12),
                  _buildTutorialCard(l10n),
                  const SizedBox(height: 28),

                  // Account Section
                  _buildSectionHeader(l10n.account, Icons.person),
                  const SizedBox(height: 12),
                  _buildAccountCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppDesign.primaryPurple.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppDesign.primaryPurple, size: 20),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppDesign.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildRewardsGrid(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppDesign.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildRewardCard(
                  icon: Icons.local_fire_department,
                  iconColor: AppDesign.accentRed,
                  label: l10n.dayStreak,
                  value: '$_languageStreakDays',
                  subtitle: _currentLanguage == 'sa' ? 'Sanskrit' : 'Hindi',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildRewardCard(
                  icon: Icons.auto_stories,
                  iconColor: AppDesign.primaryPurple,
                  label: l10n.stories,
                  value: '$_languageStoriesCompleted',
                  subtitle: _currentLanguage == 'sa' ? 'Sanskrit' : 'Hindi',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildRewardCard(
            icon: Icons.text_fields,
            iconColor: AppDesign.primaryGreen,
            label: l10n.wordsRead,
            value: '$_languageWordsRead',
            subtitle: _currentLanguage == 'sa' ? 'Sanskrit' : 'Hindi',
            fullWidth: true,
          ),
        ],
      ),
    );
  }

  Widget _buildRewardCard({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required String subtitle,
    bool fullWidth = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: fullWidth
          ? Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppDesign.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          TweenAnimationBuilder<int>(
                            tween: IntTween(
                                begin: 0, end: int.tryParse(value) ?? 0),
                            duration: const Duration(milliseconds: 1000),
                            builder: (context, count, child) {
                              return Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: iconColor,
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 6),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              subtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppDesign.textTertiary,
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
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppDesign.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: int.tryParse(value) ?? 0),
                  duration: const Duration(milliseconds: 1000),
                  builder: (context, count, child) {
                    return Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: iconColor,
                      ),
                    );
                  },
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppDesign.textTertiary,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildLanguageCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppDesign.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.chooseLanguage,
            style: const TextStyle(
              fontSize: 13,
              color: AppDesign.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          _buildLanguageOption(
            languageCode: 'hi',
            title: 'हिंदी (Hindi)',
            isSelected: _currentLanguage == 'hi',
          ),
          const SizedBox(height: 10),
          _buildLanguageOption(
            languageCode: 'sa',
            title: 'संस्कृतम् (Sanskrit)',
            isSelected: _currentLanguage == 'sa',
          ),
        ],
      ),
    );
  }

  Widget _buildReadingModeCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppDesign.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.chooseTutorMode,
            style: const TextStyle(
              fontSize: 13,
              color: AppDesign.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          _buildModeOption(
            mode: ReadingMode.sentence,
            title: l10n.sentenceModeCurrent,
            description: l10n.sentenceModeDesc,
            icon: Icons.view_stream,
            isSelected: _readingMode == ReadingMode.sentence,
          ),
          const SizedBox(height: 10),
          _buildModeOption(
            mode: ReadingMode.word,
            title: l10n.wordModeClassic,
            description: l10n.wordModeDesc,
            icon: Icons.text_fields,
            isSelected: _readingMode == ReadingMode.word,
          ),
          // const SizedBox(height: 10),
          // _buildModeOption(
          //   mode: ReadingMode.fluent,
          //   title: _currentLanguage == 'hi' || _currentLanguage == 'sa'
          //       ? ReadingMode.fluent.hindiName
          //       : ReadingMode.fluent.displayName,
          //   description: _currentLanguage == 'hi' || _currentLanguage == 'sa'
          //       ? ReadingMode.fluent.hindiDescription
          //       : ReadingMode.fluent.description,
          //   icon: Icons.speed,
          //   isSelected: _readingMode == ReadingMode.fluent,
          // ),
        ],
      ),
    );
  }

  Widget _buildSyncPopupCard(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppDesign.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppDesign.primaryGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.cloud_done_rounded,
              color: AppDesign.primaryGreen,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.notifySyncPopup,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppDesign.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.notifySyncPopupDesc,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppDesign.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _showSyncPopup,
            onChanged: (v) async {
              await _prefs.setShowSyncPopup(v);
              setState(() => _showSyncPopup = v);
            },
            activeTrackColor: AppDesign.primaryGreen.withValues(alpha: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageOption({
    required String languageCode,
    required String title,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () => _changeLanguage(languageCode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppDesign.primaryPurple.withValues(alpha: 0.1)
              : AppDesign.bgGray,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppDesign.primaryPurple : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.language,
                color: isSelected ? Colors.white : AppDesign.textTertiary,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? AppDesign.primaryPurple
                      : AppDesign.textPrimary,
                ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: AppDesign.primaryPurple,
                size: 22,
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
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppDesign.primaryPurple.withValues(alpha: 0.1)
              : AppDesign.bgGray,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppDesign.primaryPurple : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : AppDesign.textTertiary,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? AppDesign.primaryPurple
                          : AppDesign.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppDesign.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: AppDesign.primaryPurple,
                size: 22,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTutorialCard(AppLocalizations l10n) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const TutorialScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppDesign.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppDesign.primaryPurple,
                    AppDesign.primaryPurple.withValues(alpha: 0.8),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.school,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.viewTutorial,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppDesign.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.tutorialStep1Desc,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppDesign.textTertiary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppDesign.primaryPurple.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_ios,
                color: AppDesign.primaryPurple,
                size: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountCard() {
    final user = _authService.currentUser;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppDesign.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      AppDesign.primaryPurple,
                      AppDesign.primaryPurple.withValues(alpha: 0.8),
                    ],
                  ),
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
                              size: 24,
                            );
                          },
                        )
                      : const Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 24,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayName ?? 'User',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppDesign.textPrimary,
                      ),
                    ),
                    Text(
                      user?.email ?? '',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppDesign.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _handleLogout,
              icon: const Icon(Icons.logout, size: 18),
              label: Text(AppLocalizations.of(context)!.signOut),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppDesign.accentRed,
                side: BorderSide(
                  color: AppDesign.accentRed.withValues(alpha: 0.4),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isDeletingAccount ? null : _showDeleteAccountDialog,
              icon: _isDeletingAccount
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppDesign.accentRed,
                      ),
                    )
                  : const Icon(Icons.delete_forever, size: 18),
              label: Text(AppLocalizations.of(context)!.deleteAccount),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppDesign.accentRed,
                side: BorderSide(
                  color: AppDesign.accentRed.withValues(alpha: 0.4),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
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
    await _userStatsService.syncStatsToFirestore();
    await _authService.signOut();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  void _showDeleteAccountDialog() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccount),
        content: Text(l10n.deleteAccountConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _handleDeleteAccount();
            },
            style: TextButton.styleFrom(
              foregroundColor: AppDesign.accentRed,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDeleteAccount() async {
    setState(() {
      _isDeletingAccount = true;
    });

    try {
      final success = await _userStatsService.deleteAccount();

      if (!mounted) return;

      if (success) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.deleteAccountError),
            backgroundColor: AppDesign.accentRed,
          ),
        );
        setState(() {
          _isDeletingAccount = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.deleteAccountError),
          backgroundColor: AppDesign.accentRed,
        ),
      );
      setState(() {
        _isDeletingAccount = false;
      });
    }
  }
}
