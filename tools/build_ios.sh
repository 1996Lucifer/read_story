#!/bin/bash
# build_ios.sh TINYASR_SOURCE NDK MODEL.tzf SILERO_VAD.onnx : ios/TinyASR/*/libtinyasr.a and the model files in ios/Runner/models.
# Needs Docker (Rust image) and the Android NDK, whose LLVM tools join the two simulator versions.
set -e
cd "$(dirname "$0")/.."; SRC=$(realpath "$1"); BIN=$(echo "$(realpath "$2")"/toolchains/llvm/prebuilt/*/bin); OUT=$PWD/build/tinyasr; mkdir -p "$OUT" ios/TinyASR/iphoneos ios/TinyASR/iphonesimulator ios/Runner/models
docker run --rm --cpus 4 -v "$SRC:/src:ro" -v "$OUT:/out" rust:slim sh -c "T='aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios'; rustup target add \$T && cp -r /src /tmp/b && cd /tmp/b && \
  for t in \$T; do cargo rustc --release --features c-api --crate-type staticlib --target \$t --target-dir /tmp/t || exit 1; mkdir -p /out/\$t; cp /tmp/t/\$t/release/libtinyasr.a /out/\$t/; done; chown -R $(id -u):$(id -g) /out"
# Rust's own objects carry a copy in LLVM bitcode, which tools with an older LLVM cannot read
for t in aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios; do
  "$BIN/llvm-objcopy" --remove-section __LLVM,__bitcode --remove-section __LLVM,__cmdline "$OUT/$t/libtinyasr.a" "$OUT/$t/clean.a"; done
cp "$OUT/aarch64-apple-ios/clean.a" ios/TinyASR/iphoneos/libtinyasr.a
"$BIN/llvm-lipo" -create "$OUT/aarch64-apple-ios-sim/clean.a" "$OUT/x86_64-apple-ios/clean.a" -output ios/TinyASR/iphonesimulator/libtinyasr.a
cp "$SRC/include/tinyasr.h" ios/Runner/tinyasr.h; cp "$3" ios/Runner/models/sanskrit.tzf; cp "$4" ios/Runner/models/silero_vad.onnx
ls -l ios/TinyASR/* ios/Runner/models
