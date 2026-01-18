# Phonetic Matching Improvements for Sanskrit/Hindi ASR

## Overview
Enhanced phonetic matching to handle Sanskrit/Hindi phonetic equivalences and ASR confusion patterns.

## Changes Made

### 1. Confusion Pairs Expansion ([MainActivity.kt:53-106](android/app/src/main/kotlin/codewebers/read_story/MainActivity.kt#L53-L106))

#### Original Issue
- `विनयम्` (with म् halant) was not matching `विनयं` (with anusvara)
- Other common phonetic equivalences were missing

#### Added Categories

**A. Anusvara (ं) Equivalences**
```kotlin
"ं" to listOf("न", "म", "म्", "न्", "ण", "ङ", "ञ")
"म्" to listOf("ं", "म")
"न्" to listOf("ं", "न")
```
- Handles context-dependent nasal pronunciation
- म् and न् at word endings ↔ anusvara

**B. Visarga (ः) Equivalences**
```kotlin
"ः" to listOf("स", "स्", "ह", "")
"स्" to listOf("ः", "स")
```
- Often dropped in speech (रामः → राम)
- Can become स् or ह् (रामः → रामस्)

**C. Dental/Retroflex Confusion**
```kotlin
"त" to listOf("द", "ट")
"द" to listOf("त", "ड")
"ट" to listOf("त", "ड")
"ड" to listOf("द", "ट")
"न" to listOf("ं", "न्", "ण")
"ण" to listOf("न", "ं")
```
- ASR often confuses dental and retroflex consonants
- त/ट, द/ड, न/ण are phonetically similar

**D. Voiced/Voiceless Confusion**
```kotlin
"क" to listOf("ग", "ख")
"ग" to listOf("व", "क")
"प" to listOf("ब", "फ")
"ब" to listOf("प", "व", "भ")
```
- Common ASR errors in noisy conditions

**E. Sibilant Confusion**
```kotlin
"श" to listOf("स", "ष")
"स" to listOf("श", "ष")
"ष" to listOf("स", "श")
```
- Three sibilants often confused by ASR

**F. Long/Short Vowel Confusion**
```kotlin
"ि" to listOf("ी", "")
"ी" to listOf("ि", "")
"ु" to listOf("ू", "")
"ू" to listOf("ु", "")
"े" to listOf("ै", "")
"ै" to listOf("े")
"ो" to listOf("ौ", "")
"ौ" to listOf("ो")
```

**G. Nasal Consonant Variations**
```kotlin
"ङ" to listOf("ं")  // velar nasal
"ञ" to listOf("ं")  // palatal nasal
```

### 2. Text Normalization Enhancement ([MainActivity.kt:640-674](android/app/src/main/kotlin/codewebers/read_story/MainActivity.kt#L640-L674))

#### Additions

**A. Unicode Cleanup**
```kotlin
.replace("\u200D", "")  // Zero-width joiner
.replace("\u200C", "")  // Zero-width non-joiner
```

**B. Vowel Normalization**
```kotlin
.replace("े", "ा")  // e → aa
.replace("ै", "ा")  // ai → aa
.replace("ो", "ा")  // o → aa
.replace("ौ", "ा")  // au → aa
```

**C. Nasal Consonant Normalization**
```kotlin
.replace("म्", "ं")  // म् → anusvara
.replace("न्", "ं")  // न् → anusvara
.replace("ण्", "ं")  // ण् → anusvara
.replace("ङ्", "ं")  // ङ् → anusvara
.replace("ञ्", "ं")  // ञ् → anusvara
```
- All nasal consonants with halant → anusvara
- Ensures consistent matching regardless of representation

**D. Visarga Normalization**
```kotlin
.replace("ः", "")  // Visarga dropped in speech
.replace("स्", "स")  // स् with halant → स
```

**E. Dental/Retroflex Normalization**
```kotlin
.replace("ट", "त")  // Retroflex → dental
.replace("ड", "द")  // Retroflex → dental
.replace("ण", "न")  // Retroflex → dental
```
- Normalizes to dental variants for consistent comparison

## How It Works

### Example: विनयम् vs विनयं

**Before normalization:**
- Target: `विनयम्` (length 6)
- Recognized: `विनयं` (length 5)

**After normalization:**
- Target: `विनयं` (म् → ं)
- Recognized: `विनयं`

**Result:** ✓ Exact match (score = 1.0)

### Phonetic Similarity Scoring

The `phoneticSimilarity()` function uses edit distance with phonetic weights:
- **Exact match**: cost = 0
- **Phonetically similar** (in confusionPairs): cost = 1
- **Different**: cost = 2

Edit distance is converted to similarity score (0.0 to 1.0).

### Matching Threshold
- **0.7 (70%)**: Minimum score for word recognition
- **0.5 (50%)**: Partial match (visual feedback only)

## Testing

### Test Cases to Verify

1. **म् vs ं**: विनयम् ↔ विनयं ✓
2. **Visarga**: रामः ↔ राम, रामस्
3. **Dental/Retroflex**: पठति ↔ पठति, पटति
4. **Long vowels**: सीता ↔ सिता
5. **Sibilants**: शिक्षा ↔ सिक्षा

### Build Commands

```bash
flutter clean
flutter build apk --debug
flutter install
```

## Future Improvements

1. **Sandhi handling**: Compound word normalization
2. **Context-aware anusvara**: Position-based nasal selection
3. **Accent normalization**: Handle regional pronunciation variations
4. **Machine learning**: Train confusion pairs from actual ASR errors

## Files Modified

- [android/app/src/main/kotlin/codewebers/read_story/MainActivity.kt](android/app/src/main/kotlin/codewebers/read_story/MainActivity.kt)
  - Lines 53-106: Confusion pairs expansion
  - Lines 640-674: Text normalization enhancement

## References

- Sanskrit phonetics: Anusvara (ं), Visarga (ः), Halant (्)
- CTC decoding: Connectionist Temporal Classification
- Edit distance: Phonetically-weighted Levenshtein distance
