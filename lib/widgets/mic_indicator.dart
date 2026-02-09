import 'dart:math';
import 'package:flutter/material.dart';

/// Extracted widget to avoid rebuilding the entire screen on mic updates
class MicIndicator extends StatelessWidget {
  final ValueNotifier<double> micLevel;
  final bool voiceActive;

  const MicIndicator({
    super.key,
    required this.micLevel,
    required this.voiceActive,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              voiceActive ? Icons.mic : Icons.mic_none,
              color: voiceActive
                  ? const Color(0xFF10B981)
                  : const Color(0xFF94A3B8),
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ValueListenableBuilder<double>(
                  valueListenable: micLevel,
                  builder: (context, value, child) {
                    return LinearProgressIndicator(
                      value: min(value * 30, 1.0),
                      minHeight: 8,
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        voiceActive
                            ? const Color(0xFF10B981)
                            : const Color(0xFF3B82F6),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
