import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:read_story/tutor_state.dart';
import 'package:read_story/util/extension.dart';

class ReadingTutor extends StatelessWidget {
  final TutorState state;
  final VoidCallback? onTap;
  final String? message;

  final double size;

  const ReadingTutor({
    super.key,
    this.state = TutorState.idle,
    this.onTap,
    this.message,
    this.size = 150,
  });

  String _animationForState() {
    switch (state) {
      // case TutorState.listening:
      //   return 'assets/animations/tutor/listening.json';
      // case TutorState.correct:
      //   return 'assets/animations/tutor/happy.json';
      // case TutorState.thinking:
      //   return 'assets/animations/tutor/thinking.json';
      // case TutorState.incorrect:
      //   return 'assets/animations/tutor/incorrect.json';
      // case TutorState.idle:
      //   return 'assets/animations/tutor/idle.json';
      case TutorState.idle:
        return 'assets/animations/tutor/idle.lottie';
      default:
        return 'assets/animations/tutor/speaking.lottie';
    }
  }

  Future<LottieComposition?> customDecoder(List<int> bytes) {
    return LottieComposition.decodeZip(
      bytes,
      filePicker: (files) => files.firstWhereOrNull(
        (f) => f.name.endsWith('.json') && f.name != 'manifest.json',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Lottie.asset(
          _animationForState(),
          fit: BoxFit.contain,
          repeat: true,
          decoder: customDecoder,
        ),
      ),
    );
  }
}
