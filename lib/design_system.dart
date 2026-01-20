import 'package:flutter/material.dart';

/// Modern design system for Read Story app
/// Provides consistent colors, gradients, styles, and components
class AppDesign {
  // ================= COLORS =================
  static const primaryPurple = Color(0xFF8B5CF6);
  static const primaryGreen = Color(0xFF10B981);
  static const accentOrange = Color(0xFFF97316);
  static const accentRed = Color(0xFFEF4444);
  static const accentYellow = Color(0xFFF59E0B);

  // Light green variations (for the new design)
  static const lightGreen = Color(0xFF4ADE80);
  static const softGreen = Color(0xFFBBF7D0);
  static const paleGreen = Color(0xFFDCFCE7);

  // Text colors
  static const textPrimary = Color(0xFF1E293B);
  static const textSecondary = Color(0xFF64748B);
  static const textTertiary = Color(0xFF94A3B8);

  // Background colors
  static const bgSlate = Color(0xFFF8FAFC);
  static const bgBlue = Color(0xFFEFF6FF);
  static const bgPurple = Color(0xFFFAF5FF);
  static const bgGray = Color(0xFFF1F5F9);
  static const bgWhite = Color(0xFFFFFFFF);
  static const bgGreen = Color(0xFFF0FDF4);

  // Border and divider colors
  static const border = Color(0xFFE2E8F0);

  // ================= GRADIENTS =================

  /// Main app background gradient
  static const backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      bgSlate,
      bgBlue,
      bgPurple,
    ],
  );

  /// Clean white background gradient (new modern style)
  static const cleanBackgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      bgWhite,
      bgSlate,
    ],
  );

  /// Purple gradient for primary elements
  static LinearGradient purpleGradient({double opacity = 1.0}) =>
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primaryPurple.withValues(alpha: opacity),
          primaryPurple.withValues(alpha: opacity * 0.85),
        ],
      );

  /// Green gradient for success elements
  static LinearGradient greenGradient({double opacity = 1.0}) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primaryGreen.withValues(alpha: opacity),
          primaryGreen.withValues(alpha: opacity * 0.85),
        ],
      );

  /// White card gradient
  static LinearGradient cardGradient({double opacity = 1.0}) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: opacity),
          Colors.white.withValues(alpha: opacity * 0.95),
        ],
      );

  // ================= SHADOWS =================

  /// Soft shadow for cards
  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 20,
          offset: const Offset(0, 4),
          spreadRadius: -2,
        ),
        BoxShadow(
          color: primaryPurple.withValues(alpha: 0.08),
          blurRadius: 30,
          offset: const Offset(0, 10),
          spreadRadius: -5,
        ),
      ];

  /// Medium shadow for elevated cards
  static List<BoxShadow> mediumShadow(Color color) => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 20,
          offset: const Offset(0, 8),
          spreadRadius: -4,
        ),
        BoxShadow(
          color: color.withValues(alpha: 0.12),
          blurRadius: 40,
          offset: const Offset(0, 16),
          spreadRadius: -8,
        ),
      ];

  /// Strong glow shadow for accent elements
  static List<BoxShadow> glowShadow(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.5),
          blurRadius: 30,
          spreadRadius: 5,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: color.withValues(alpha: 0.3),
          blurRadius: 60,
          spreadRadius: 10,
        ),
      ];

  // ================= TEXT STYLES =================

  /// Large title style (40px, bold)
  static const TextStyle titleLarge = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w900,
    color: textPrimary,
    letterSpacing: -0.5,
    height: 1.2,
  );

  /// Medium title style (32px, bold)
  static const TextStyle titleMedium = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.bold,
    color: textPrimary,
  );

  /// Small title style (20px, bold)
  static const TextStyle titleSmall = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: textPrimary,
  );

  /// Body text style (16px)
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 16,
    color: textSecondary,
  );

  /// Small text style (14px)
  static const TextStyle bodySmall = TextStyle(
    fontSize: 14,
    color: textSecondary,
  );

  /// Caption style (12px)
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    color: textTertiary,
  );

  // ================= COMPONENTS =================

  /// Welcome header with personalized greeting (like "Mike, Welcome Back")
  static Widget buildWelcomeHeader({
    required String userName,
    required String greeting,
    Color nameColor = primaryGreen,
  }) {
    // Get first name only
    // final firstName = userName.split(' ').first;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // User name in accent color
          Text(
            '$userName,',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: nameColor,
              height: 1.2,
            ),
          ),
          // Greeting text
          Text(
            greeting,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: textPrimary,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  /// Section title (like "Today's Stories")
  static Widget buildSectionTitle(String title, {EdgeInsets? padding}) {
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
      ),
    );
  }

  /// Modern header with logo, title and subtitle
  static Widget buildModernHeader({
    required String title,
    required String subtitle,
    required Color accentColor,
    IconData icon = Icons.auto_stories_rounded,
  }) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // Animated logo with glow
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.elasticOut,
            builder: (context, value, child) {
              return Transform.scale(
                scale: 0.5 + (value * 0.5),
                child: Opacity(
                  opacity: value.clamp(0.0, 1.0),
                  child: child,
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: purpleGradient(),
                boxShadow: glowShadow(accentColor),
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 48,
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Title with animation
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOut,
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, 30 * (1 - value)),
                child: Opacity(
                  opacity: value,
                  child: child,
                ),
              );
            },
            child: Text(
              title,
              style: titleLarge,
            ),
          ),
          const SizedBox(height: 8),

          // Subtitle badge with animation
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeOut,
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: child,
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Text(
                subtitle,
                style: TextStyle(
                  fontSize: 16,
                  color: accentColor,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Modern card container
  static Widget buildCard({
    required Widget child,
    Color? borderColor,
    List<BoxShadow>? shadow,
    double borderRadius = 24,
    EdgeInsets? padding,
  }) {
    return Container(
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: cardGradient(),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? Colors.white.withValues(alpha: 0.8),
          width: 1.5,
        ),
        boxShadow: shadow ?? softShadow,
      ),
      child: child,
    );
  }

  /// Section header with icon
  static Widget buildSectionHeader(String title, IconData icon,
      {Color? color}) {
    return Row(
      children: [
        Icon(icon, color: color ?? primaryPurple, size: 24),
        const SizedBox(width: 8),
        Text(
          title,
          style: titleSmall,
        ),
      ],
    );
  }

  /// Modern elevated button
  static Widget buildButton({
    required String text,
    required VoidCallback? onPressed,
    required Color color,
    IconData? icon,
    bool expanded = false,
  }) {
    final button = ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
        shadowColor: color.withValues(alpha: 0.4),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20),
            const SizedBox(width: 8),
          ],
          Text(
            text,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }

  /// Animated filter chip
  static Widget buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color accentColor,
    IconData? icon,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accentColor,
                    accentColor.withValues(alpha: 0.85),
                  ],
                )
              : const LinearGradient(
                  colors: [
                    Colors.white,
                    bgGray,
                  ],
                ),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: isSelected ? accentColor.withValues(alpha: 0.3) : border,
            width: isSelected ? 2 : 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected && icon != null)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(
                  icon,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 14,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
