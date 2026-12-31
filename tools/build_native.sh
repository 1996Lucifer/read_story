#!/bin/bash
# build_native.sh TINYASR_SOURCE NDK MODEL.tzf.gz SILERO_VAD.onnx
# Builds libread_story_asr.so for Android and puts the Sanskrit model into the app's assets. Needs Docker (Rust image).
set -e
cd "$(dirname "$0")/.."; MAIN=$PWD/android/app/src/main; SRC=$(realpath "$1"); NDK=$(realpath "$2"); MODEL=$(realpath "$3"); VAD=$(realpath "$4")
OUT=$PWD/build/tinyasr; mkdir -p "$OUT" "$MAIN/assets/models"; BIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
docker run --rm --cpus 4 -v "$SRC:/src:ro" -v "$OUT:/out" rust:slim sh -c "rustup target add aarch64-linux-android thumbv7neon-linux-androideabi x86_64-linux-android && cp -r /src /tmp/b && cd /tmp/b && \
  for t in aarch64-linux-android thumbv7neon-linux-androideabi x86_64-linux-android; do cargo build --release --features c-api --target \$t --target-dir /tmp/t || exit 1; mkdir -p /out/\$t; cp /tmp/t/\$t/release/libtinyasr.a /out/\$t/; done; chown -R $(id -u):$(id -g) /out"
build() { mkdir -p "$MAIN/jniLibs/$1"
  "$BIN/$2-clang" -O2 -fPIC -shared -fvisibility=hidden -Wall -Wl,-z,max-page-size=16384 -Wl,--gc-sections -Wl,--exclude-libs,ALL -s -I"$SRC/include" \
    "$MAIN/cpp/tinyasr_jni.c" "$OUT/$3/libtinyasr.a" -lm -ldl -llog -o "$MAIN/jniLibs/$1/libread_story_asr.so"; }
build arm64-v8a aarch64-linux-android24 aarch64-linux-android
build armeabi-v7a armv7a-linux-androideabi24 thumbv7neon-linux-androideabi
build x86_64 x86_64-linux-android24 x86_64-linux-android
cp "$MODEL" "$MAIN/assets/models/sanskrit.tzfz"; gzip -9nc "$VAD" > "$MAIN/assets/models/silero_vad.onnxz"
ls -l "$MAIN"/jniLibs/*/libread_story_asr.so "$MAIN"/assets/models
