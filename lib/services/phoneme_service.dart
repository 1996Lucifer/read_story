// import 'package:flutter/foundation.dart';

// class PhonemeService {
//   // =========================================================
//   // CLEANUP
//   // =========================================================
//   static final RegExp _cleanup = RegExp(r'[^\p{L}\p{M}]', unicode: true);

//   String normalize(String input) {
//     return input.replaceAll(_cleanup, '').replaceAll(RegExp(r'\s+'), '');
//   }

//   // =========================================================
//   // SANDHI RELAXER (SAFE – DOES NOT DELETE CORE PHONEMES)
//   // =========================================================
//   String _sandhiRelax(String s) {
//     return s
//         // nasal variants
//         .replaceAll('ँ', 'ं')

//         // aspirated → unaspirated
//         .replaceAll('ख', 'क')
//         .replaceAll('घ', 'ग')
//         .replaceAll('छ', 'च')
//         .replaceAll('ठ', 'ट')
//         .replaceAll('थ', 'त')
//         .replaceAll('ध', 'द')
//         .replaceAll('फ', 'प')
//         .replaceAll('भ', 'ब')

//         // common conjunct collapses
//         .replaceAll('च्छ', 'छ')
//         .replaceAll('त्त', 'त');
//   }

//   // =========================================================
//   // PHONEME RELAX (MATCH-TIME ONLY)
//   // =========================================================
//   String _relax(String p) {
//     const replacements = {
//       'आ': 'अ',
//       'ई': 'इ',
//       'ऊ': 'उ',
//       'ं': 'ं',
//       'ः': 'ः',
//       'ह': 'ह',
//     };

//     var out = p;
//     replacements.forEach((k, v) {
//       out = out.replaceAll(k, v);
//     });
//     return out;
//   }

//   // =========================================================
//   // WORD → PHONEMES
//   // Example:
//   // "अहं" → ["अ","ह","ं"]
//   // "गच्छामि" → ["ग","छ","छ","ा","म","ि"]
//   // =========================================================
//   List<String> wordToPhonemes(String word) {
//     final n = normalize(word);
//     if (n.isEmpty) return const [];

//     final out = <String>[];

//     for (int i = 0; i < n.length; i++) {
//       // detect conjunct like "च्छ"
//       if (i + 1 < n.length && n.substring(i, i + 2) == 'च्छ') {
//         out.add('च्छ');
//         i++;
//         continue;
//       }
//       out.add(n[i]);
//     }

//     debugPrint('wordToPhonemes: "$word" → ${out.join()}');
//     return out;
//   }

//   // =========================================================
//   // TEXT → PHONEMES (FROM ASR)
//   // Handles broken ASR like:
//   // "त हं" → ["त","ह","ं"]
//   // =========================================================
//   List<String> textToPhonemes(String text) {
//     final n = normalize(text);
//     if (n.isEmpty) return const [];

//     final out = n.split('');
//     debugPrint('textToPhonemes: "$text" → ${out.join()}');
//     return out;
//   }

//   // =========================================================
//   // MATCH SCORE (CORE LOGIC)
//   // =========================================================
//   double matchScore(List<String> spoken, List<String> target) {
//     if (spoken.isEmpty || target.isEmpty) return 0.0;

//     final s = spoken.map(_relax).map(_sandhiRelax).toList();
//     final t = target.map(_relax).map(_sandhiRelax).toList();

//     // -------------------------------------------------------
//     // FIX 1: VERY SHORT WORDS
//     // अहं, कः, सः, तत्, यः
//     // -------------------------------------------------------
//     if (t.length <= 3) {
//       for (final sp in s) {
//         if (t.contains(sp)) {
//           return 0.7; // force advance
//         }
//       }
//     }

//     // -------------------------------------------------------
//     // FIX 2: SUBSEQUENCE MATCH (CTC-FRIENDLY)
//     // -------------------------------------------------------
//     int ti = 0;
//     for (int si = 0; si < s.length && ti < t.length; si++) {
//       if (s[si] == t[ti]) {
//         ti++;
//       }
//     }

//     final score = ti / t.length;

//     // -------------------------------------------------------
//     // FIX 3: LENIENT FLOOR FOR MEDIUM WORDS
//     // -------------------------------------------------------
//     if (t.length <= 4 && score >= 0.4) {
//       return 0.6;
//     }

//     return score.clamp(0.0, 1.0);
//   }

//   // =========================================================
//   // DEBUG HELPERS
//   // =========================================================
//   String debugWord(String word) => wordToPhonemes(word).join('·');

//   String debugText(String text) => textToPhonemes(text).join('·');
// }
