#!/bin/bash
# build_web.sh TINYASR_SOURCE MODEL.tzf.gz SILERO_VAD.onnx : web/tinyasr.wasm and the model files in web/models. Needs Docker (Rust image).
set -e
cd "$(dirname "$0")/.."; SRC=$(realpath "$1"); mkdir -p build/tinyasr web/models
docker run --rm --cpus 3 -v "$SRC:/src:ro" -v "$PWD/tools/wasm:/w:ro" -v "$PWD/build/tinyasr:/out" rust:slim sh -c "rustup target add wasm32-unknown-unknown && cp -r /w /tmp/w && cd /tmp/w && \
  RUSTFLAGS='-C target-feature=+simd128,+bulk-memory' cargo build --release --target wasm32-unknown-unknown && install -o $(id -u) -g $(id -g) -m 644 target/wasm32-unknown-unknown/release/read_story_asr.wasm /out/tinyasr.wasm"
cp build/tinyasr/tinyasr.wasm web/tinyasr.wasm; cp "$2" web/models/sanskrit.tzfz; gzip -9nc "$3" > web/models/silero_vad.onnxz; ls -l web/tinyasr.wasm web/models
