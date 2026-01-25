import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/app_version_service.dart';
import '../services/content_sync_config_service.dart';
import '../services/preferences_service.dart';
import '../services/story_service.dart';
import '../widgets/app_version_popup.dart';
import '../widgets/new_content_sync_popup.dart';
import 'games_hub_screen.dart';
import 'settings_screen.dart';
import 'story_selection_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  int _currentIndex = 0;
  late AnimationController _iconAnimationController;
  late AnimationController _fabAnimationController;

  final List<Widget> _screens = [
    const StorySelectionScreen(),
    const GamesHubScreen(),
    const SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _iconAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fabAnimationController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showPendingPopups());
  }

  Future<void> _showPendingPopups() async {
    if (!mounted) return;
    final optionalInfo = AppVersionService.pendingOptionalUpdateInfo;
    if (optionalInfo != null) {
      AppVersionService.pendingOptionalUpdateInfo = null;
      await AppVersionPopup.show(
        context,
        info: optionalInfo,
        onDismiss: () {
          if (!mounted) return;
          _showNewContentPopupIfNeeded();
        },
      );
    } else {
      await _showNewContentPopupIfNeeded();
    }
  }

  /// Shows the "new stories and game words synced" popup only when enabled by
  /// Remote Config (content_sync_config), user preference (Settings), and when
  /// StoryService actually had new content (lastFetchActivated). Consumes
  /// lastFetchActivated in all cases so it is not shown again.
  Future<void> _showNewContentPopupIfNeeded() async {
    if (!mounted) return;
    final fromRemote =
        ContentSyncConfigService.getShowSyncPopupFromRemoteConfig();
    final fromUser = await PreferencesService().getShowSyncPopup();
    if (!mounted) return;
    if (!fromRemote || !fromUser) {
      StoryService.consumeLastFetchActivated();
      return;
    }
    if (!StoryService.consumeLastFetchActivated()) return;
    if (!mounted) return;
    await NewContentSyncPopup.show(context);
  }

  @override
  void dispose() {
    _iconAnimationController.dispose();
    _fabAnimationController.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    if (_currentIndex != index) {
      _iconAnimationController.reset();
      _iconAnimationController.forward();
      setState(() {
        _currentIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.easeInOutCubic,
            switchOutCurve: Curves.easeInOutCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.15, 0),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeInOutCubic,
                  )),
                  child: child,
                ),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(_currentIndex),
              child: _screens[_currentIndex],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildFloatingNavBar(localizations),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingNavBar(AppLocalizations? localizations) {
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: 20 + bottomPadding, left: 24, right: 24),
      child: Container(
        height: 65,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.95),
              Colors.white.withValues(alpha: 0.9),
            ],
          ),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.6),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.08),
              blurRadius: 25,
              offset: const Offset(0, 8),
              spreadRadius: -5,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  icon: Icons.auto_stories_rounded,
                  label: localizations?.stories ?? 'Stories',
                  index: 0,
                  color: const Color(0xFF8B5CF6),
                ),
                _buildNavItem(
                  icon: Icons.games_rounded,
                  label: localizations?.game ?? 'Game',
                  index: 1,
                  color: const Color(0xFF8B5CF6),
                ),
                _buildNavItem(
                  icon: Icons.settings_rounded,
                  label: localizations?.settings ?? 'Settings',
                  index: 2,
                  color: const Color(0xFF8B5CF6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
    required Color color,
  }) {
    final isSelected = _currentIndex == index;

    return Flexible(
      flex: isSelected ? 2 : 1,
      child: GestureDetector(
        onTap: () => _onTabTapped(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.15),
                      color.withValues(alpha: 0.08),
                    ],
                  )
                : null,
            borderRadius: BorderRadius.circular(20),
            border: isSelected
                ? Border.all(
                    color: color.withValues(alpha: 0.3),
                    width: 1.5,
                  )
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  switchInCurve: Curves.easeInOutCubic,
                  switchOutCurve: Curves.easeInOutCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: animation,
                        child: child,
                      ),
                    );
                  },
                  child: Icon(
                    icon,
                    key: ValueKey(isSelected),
                    color: isSelected ? color : const Color(0xFF94A3B8),
                    size: 22,
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeInOutCubic,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: isSelected
                        ? [
                            const SizedBox(width: 8),
                            Text(
                              label,
                              style: TextStyle(
                                color: color,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ]
                        : [const SizedBox.shrink()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
