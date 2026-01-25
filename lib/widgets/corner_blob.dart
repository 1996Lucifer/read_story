import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Custom painter for the decorative corner blob design
/// Inspired by modern app UI patterns with organic shapes
class CornerBlobPainter extends CustomPainter {
  final Color color;
  final bool isTopRight;

  CornerBlobPainter({
    required this.color,
    this.isTopRight = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (isTopRight) {
      // Layer 1: Large background blob with gradient
      final bgPath = Path();
      bgPath.moveTo(size.width * 0.2, 0);
      bgPath.quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.08,
        size.width * 0.5,
        size.height * 0.18,
      );
      bgPath.quadraticBezierTo(
        size.width * 0.7,
        size.height * 0.32,
        size.width * 0.78,
        size.height * 0.55,
      );
      bgPath.quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.75,
        size.width,
        size.height * 0.85,
      );
      bgPath.lineTo(size.width, 0);
      bgPath.close();

      final bgPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.3, 0),
          Offset(size.width, size.height * 0.7),
          [
            color.withValues(alpha: 0.15),
            color.withValues(alpha: 0.25),
          ],
        )
        ..style = PaintingStyle.fill;
      canvas.drawPath(bgPath, bgPaint);

      // Layer 2: Middle blob with richer gradient
      final midPath = Path();
      midPath.moveTo(size.width * 0.4, 0);
      midPath.quadraticBezierTo(
        size.width * 0.55,
        size.height * 0.1,
        size.width * 0.68,
        size.height * 0.2,
      );
      midPath.quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.35,
        size.width * 0.92,
        size.height * 0.55,
      );
      midPath.quadraticBezierTo(
        size.width * 0.98,
        size.height * 0.7,
        size.width,
        size.height * 0.75,
      );
      midPath.lineTo(size.width, 0);
      midPath.close();

      final midPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.5, 0),
          Offset(size.width, size.height * 0.6),
          [
            color.withValues(alpha: 0.4),
            color.withValues(alpha: 0.55),
          ],
        )
        ..style = PaintingStyle.fill;
      canvas.drawPath(midPath, midPaint);

      // Layer 3: Primary blob with solid gradient
      final primaryPath = Path();
      primaryPath.moveTo(size.width * 0.55, 0);
      primaryPath.quadraticBezierTo(
        size.width * 0.7,
        size.height * 0.08,
        size.width * 0.82,
        size.height * 0.18,
      );
      primaryPath.quadraticBezierTo(
        size.width * 0.95,
        size.height * 0.32,
        size.width,
        size.height * 0.5,
      );
      primaryPath.lineTo(size.width, 0);
      primaryPath.close();

      final primaryPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.6, 0),
          Offset(size.width, size.height * 0.45),
          [
            color.withValues(alpha: 0.7),
            color,
          ],
        )
        ..style = PaintingStyle.fill;
      canvas.drawPath(primaryPath, primaryPaint);

      // Layer 4: Accent highlight blob
      final accentPath = Path();
      accentPath.moveTo(size.width * 0.72, 0);
      accentPath.quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.05,
        size.width * 0.92,
        size.height * 0.12,
      );
      accentPath.quadraticBezierTo(
        size.width * 0.98,
        size.height * 0.2,
        size.width,
        size.height * 0.28,
      );
      accentPath.lineTo(size.width, 0);
      accentPath.close();

      final accentPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.75, 0),
          Offset(size.width, size.height * 0.25),
          [
            _lightenColor(color, 0.15),
            color,
          ],
        )
        ..style = PaintingStyle.fill;
      canvas.drawPath(accentPath, accentPaint);
    }
  }

  Color _lightenColor(Color color, double amount) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  bool shouldRepaint(covariant CornerBlobPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isTopRight != isTopRight;
}

/// Corner blob widget with optional search icon
class CornerBlob extends StatelessWidget {
  final Color color;
  final double width;
  final double height;

  const CornerBlob({
    super.key,
    required this.color,
    this.width = 200,
    this.height = 200,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        size: Size(width, height),
        painter: CornerBlobPainter(color: color),
      ),
    );
  }
}

/// Floating decorative circles for background
class FloatingCircle extends StatelessWidget {
  final Color color;
  final double size;
  final double opacity;

  const FloatingCircle({
    super.key,
    required this.color,
    this.size = 60,
    this.opacity = 0.3,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: opacity),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Story card widget matching the design
class StoryCard extends StatelessWidget {
  final String title;
  final String description;
  final String? imageUrl;
  final Color overlayColor;
  final VoidCallback? onTap;

  const StoryCard({
    super.key,
    required this.title,
    required this.description,
    this.imageUrl,
    this.overlayColor = const Color(0xFF10B981),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        height: 220,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Background image or gradient
              if (imageUrl != null)
                Image.network(
                  imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildGradientBackground();
                  },
                )
              else
                _buildGradientBackground(),

              // Gradient overlay
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.7),
                    ],
                  ),
                ),
              ),

              // Content
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildGradientBackground() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            overlayColor.withValues(alpha: 0.8),
            overlayColor.withValues(alpha: 0.6),
            const Color(0xFF1A1A2E),
          ],
        ),
      ),
    );
  }
}

/// Reusable screen background decoration widget
/// Provides consistent decorative elements across all screens
class ScreenBackground extends StatelessWidget {
  final Widget child;
  final Color color;
  final bool showCornerBlob;
  final bool showFloatingCircles;
  final double cornerBlobWidth;
  final double cornerBlobHeight;

  /// Custom positioned floating circles (optional)
  /// If not provided, default circles will be shown
  final List<ScreenFloatingCircle>? floatingCircles;

  const ScreenBackground({
    super.key,
    required this.child,
    this.color = const Color(0xFF8B5CF6), // AppDesign.primaryPurple
    this.showCornerBlob = true,
    this.showFloatingCircles = true,
    this.cornerBlobWidth = 160,
    this.cornerBlobHeight = 160,
    this.floatingCircles = const [
      ScreenFloatingCircle(top: 200, left: -25, size: 60, opacity: 0.12),
    ],
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Main content
        child,

        // Corner blob decoration (IgnorePointer so it doesn't block taps on UI elements)
        if (showCornerBlob)
          Positioned(
            top: 0,
            right: 0,
            child: IgnorePointer(
              child: CornerBlob(
                color: color,
                width: cornerBlobWidth,
                height: cornerBlobHeight,
              ),
            ),
          ),

        // Floating decorative circles (IgnorePointer so they don't block taps)
        if (showFloatingCircles) ..._buildFloatingCircles(),
      ],
    );
  }

  List<Widget> _buildFloatingCircles() {
    if (floatingCircles != null && floatingCircles!.isNotEmpty) {
      return floatingCircles!.map((circle) {
        return Positioned(
          top: circle.top,
          bottom: circle.bottom,
          left: circle.left,
          right: circle.right,
          child: IgnorePointer(
            child: FloatingCircle(
              color: circle.color ?? color,
              size: circle.size,
              opacity: circle.opacity,
            ),
          ),
        );
      }).toList();
    }

    // Default floating circles
    return [
      Positioned(
        top: 150,
        left: -30,
        child: IgnorePointer(
          child: FloatingCircle(
            color: color,
            size: 80,
            opacity: 0.12,
          ),
        ),
      ),
      Positioned(
        bottom: 100,
        right: -20,
        child: IgnorePointer(
          child: FloatingCircle(
            color: color,
            size: 60,
            opacity: 0.1,
          ),
        ),
      ),
    ];
  }
}

/// Configuration for a floating circle in ScreenBackground
class ScreenFloatingCircle {
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double size;
  final double opacity;
  final Color? color;

  const ScreenFloatingCircle({
    this.top,
    this.bottom,
    this.left,
    this.right,
    this.size = 60,
    this.opacity = 0.12,
    this.color,
  });
}

/// Author card widget for "Best Authors" section
class AuthorCard extends StatelessWidget {
  final String name;
  final String subtitle;
  final String? avatarUrl;
  final bool isFollowing;
  final VoidCallback? onFollowTap;

  const AuthorCard({
    super.key,
    required this.name,
    required this.subtitle,
    this.avatarUrl,
    this.isFollowing = false,
    this.onFollowTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFF1F5F9),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: avatarUrl != null
                ? ClipOval(
                    child: Image.network(
                      avatarUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return _buildAvatarPlaceholder();
                      },
                    ),
                  )
                : _buildAvatarPlaceholder(),
          ),
          const SizedBox(width: 12),

          // Name and subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Color(0xFF1E293B),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

          // Follow button
          GestureDetector(
            onTap: onFollowTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: isFollowing
                    ? const Color(0xFFF1F5F9)
                    : const Color(0xFF10B981).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isFollowing
                      ? const Color(0xFFE2E8F0)
                      : const Color(0xFF10B981),
                  width: 1.5,
                ),
              ),
              child: Text(
                isFollowing ? 'Unfollow' : 'Follow',
                style: TextStyle(
                  color: isFollowing
                      ? const Color(0xFF64748B)
                      : const Color(0xFF10B981),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarPlaceholder() {
    return Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(
          color: Color(0xFF10B981),
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
