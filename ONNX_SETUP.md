# ONNX Model Integration Guide

This guide explains how to use your ONNX model for Android and iOS in the Sanskrit Read Story app.

## Setup Completed

### 1. Dependencies Added (`pubspec.yaml`)
- `onnxruntime: ^1.4.1` - ONNX Runtime Flutter plugin for model inference
- `path_provider: ^2.1.2` - For accessing local file paths
- Model asset path: `assets/models/`

### 2. Android Configuration (`android/app/build.gradle.kts`)
- Added `noCompress` for `.onnx` files to prevent compression
- Set `minSdk = 24` (required by ONNX Runtime)
- Added NDK ABI filters for all architectures
- Added packaging options to handle duplicate libraries

### 3. iOS Configuration (`ios/Podfile`)
- iOS platform set to 16.0 for best compatibility
- Static framework linkage enabled
- Microphone permission configured

### 4. ONNX Service (`lib/services/onnx_asr_service.dart`)
A complete service for:
- Loading the ONNX model from assets
- Recording audio from microphone
- Running inference on audio data
- CTC decoding for speech recognition

## How to Use

### 1. Place Your Model
Ensure your ONNX model is at:
```
assets/models/model.onnx
```

### 2. Update Vocabulary (IMPORTANT!)
Edit `lib/services/onnx_asr_service.dart` and update the `vocab` list to match your model's vocabulary:

```dart
final List<String> vocab = [
  "",      // 0: blank/CTC token
  " ",     // 1: space
  // Add your vocabulary characters here...
];
```

### 3. Adjust Model Input/Output Shapes
The service assumes:
- **Input**: `[1, audio_length]` - Raw audio samples (16kHz, mono, float32)
- **Output**: `[1, time_steps, vocab_size]` or `[time_steps, vocab_size]`

If your model has different shapes, modify `_processAudio()` in `onnx_asr_service.dart`.

### 4. Run the App

```bash
# Get dependencies
flutter pub get

# For iOS - install pods
cd ios && pod install && cd ..

# Run on Android
flutter run -d android

# Run on iOS
flutter run -d ios
```

## Troubleshooting

### Model Loading Issues
1. Make sure the model file exists at `assets/models/model.onnx`
2. Check that `pubspec.yaml` includes the assets folder
3. Run `flutter clean && flutter pub get`

### Android Build Issues
```bash
cd android
./gradlew clean
cd ..
flutter clean
flutter pub get
flutter run
```

### iOS Build Issues
```bash
cd ios
rm -rf Pods Podfile.lock
pod install --repo-update
cd ..
flutter clean
flutter pub get
flutter run
```

### Model Compatibility
The `onnxruntime` plugin supports models with:
- ONNX opset version 7-18
- Standard ONNX operators

If your model uses custom operators, you may need to convert it.

## Model Input/Output Format

### Expected Input Format
- Sample rate: 16000 Hz
- Channels: 1 (mono)
- Format: Float32 normalized to [-1.0, 1.0]

### Expected Output Format
- CTC output with shape `[batch, time_steps, vocab_size]`
- Softmax/log-softmax probabilities for each character

## Architecture Notes

```
┌─────────────────────────────────────────────────────────────┐
│                        Flutter App                          │
├─────────────────────────────────────────────────────────────┤
│  main.dart (BoloScreen)                                     │
│    └── OnnxASRService                                       │
│          ├── Initialize ONNX Runtime                        │
│          ├── Load model from assets                         │
│          ├── Record audio (16kHz mono)                      │
│          ├── Run inference                                  │
│          └── CTC decode output                              │
├─────────────────────────────────────────────────────────────┤
│                    Native Platforms                          │
├──────────────────────────┬──────────────────────────────────┤
│         Android          │              iOS                  │
│  ONNX Runtime (NDK)      │  ONNX Runtime (Framework)        │
│  minSdk: 24              │  iOS 13.0+                       │
│  All ABIs supported      │  Static linkage                  │
└──────────────────────────┴──────────────────────────────────┘
```

## Files Modified/Created

| File | Description |
|------|-------------|
| `pubspec.yaml` | Added onnxruntime dependency |
| `android/app/build.gradle.kts` | Android ONNX configuration |
| `ios/Podfile` | iOS ONNX configuration |
| `lib/services/onnx_asr_service.dart` | **NEW** - ONNX inference service |
| `lib/main.dart` | Updated to use ONNX service |
| `analysis_options.yaml` | Fixed linting configuration |

