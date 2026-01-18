# Sanskrit Read Story - Whisper.cpp

A Flutter mobile app for Sanskrit reading practice using Whisper.cpp for speech recognition.

## Features

- **Offline Speech Recognition**: Uses Whisper.cpp with ggml quantized models
- **Sanskrit Support**: Optimized for Sanskrit pronunciation using Hindi language model
- **Read-Along Experience**: Interactive word-by-word reading practice
- **Text-to-Speech**: Tap words to hear correct pronunciation
- **Fully Offline**: All processing happens on-device

## Technology Stack

- **Flutter**: Cross-platform mobile framework
- **Whisper.cpp**: Fast inference of OpenAI's Whisper models
- **ggml**: Efficient machine learning inference library
- **Flutter TTS**: Text-to-speech for pronunciation guidance

## Project Structure

```
lib/
├── main.dart              # Main app entry point
└── services/
    └── whisper_service.dart  # Whisper.cpp integration service

assets/
└── model/
    └── ggml-sanskrit-q5_1.bin  # Quantized Whisper model for Sanskrit
```

## Setup

### Prerequisites

- Flutter SDK (>=3.1.0)
- Android Studio / Xcode
- Whisper ggml model for Sanskrit

### Installation

1. Clone the repository:
```bash
git clone <your-repo-url>
cd read_story
```

2. Install dependencies:
```bash
flutter pub get
```

3. Ensure the ggml model is in the assets folder:
```
assets/model/ggml-sanskrit-q5_1.bin
```

4. Run the app:
```bash
flutter run
```

## How It Works

1. **Model Loading**: On startup, the app copies the ggml model from assets to app storage
2. **Audio Recording**: Captures microphone input at 16kHz (Whisper's native sample rate)
3. **Streaming Recognition**: Accumulates 3-second audio chunks for processing
4. **Transcription**: Whisper.cpp transcribes audio chunks in real-time
5. **Word Matching**: Compares transcribed text with expected Sanskrit words
6. **Progress Tracking**: Advances through the story as words are correctly spoken

## Model Details

- **Format**: GGML quantized (Q5_1)
- **Language**: Hindi (used for Sanskrit recognition)
- **Size**: Optimized for mobile deployment
- **Inference**: On-device using whisper_flutter_new package

## Customization

### Change Story Words

Edit the `_words` list in [lib/main.dart](lib/main.dart):

```dart
final List<String> _words = ['एकः', 'काकः', 'पिपासितः', 'आसीत्', 'सः', 'जलार्थम्'];
```

### Adjust Buffer Size

Modify the buffer duration in [lib/services/whisper_service.dart](lib/services/whisper_service.dart):

```dart
static const int _bufferSizeSeconds = 3; // Seconds of audio to accumulate
```

## Performance

- **Model Load Time**: ~2-5 seconds on modern devices
- **Transcription Latency**: ~1-3 seconds per 3-second audio chunk
- **Memory Usage**: ~200-300 MB with model loaded
- **Battery Impact**: Moderate during active recording

## Permissions

The app requires microphone permission for audio recording.

## License

This project is licensed under the MIT License.

## Acknowledgments

- OpenAI for Whisper models
- ggerganov for whisper.cpp and ggml
- Flutter community for mobile development framework
