# Add project specific ProGuard rules here.
# By default, the flags in this file are appended to flags specified
# in /usr/local/Cellar/android-sdk/24.3.3/tools/proguard/proguard-android.txt

# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class com.google.firebase.** { *; }

# Don't warn about Play Core missing classes (optional dependency)
-dontwarn com.google.android.play.core.**
-dontnote com.google.android.play.core.**

# ONNX Runtime
-keep class ai.onnxruntime.** { *; }
-keep class com.microsoft.onnxruntime.** { *; }

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep custom application class
-keep class codewebers.read_story.** { *; }

# Text-to-Speech (TTS) - Prevent stripping TTS classes on Samsung devices
-keep class android.speech.tts.** { *; }
-keep interface android.speech.tts.** { *; }
-keepclassmembers class * {
    *** *Tts*(...);
}
-keep class com.google.android.tts.** { *; }
