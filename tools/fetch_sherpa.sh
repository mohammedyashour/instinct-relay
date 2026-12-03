#!/bin/sh
# Downloads the sherpa-onnx 1.13.8 Android library (used by the offline voices) into app/libs and app/jniLibs.
# Version 1.13.8 is used on purpose: it is the last release that still phonemizes Arabic with espeak-ng, which the Arabic models need.
set -e
cd "$(dirname "$0")/.."
curl -fsSL -o /tmp/sherpa.aar https://github.com/k2-fsa/sherpa-onnx/releases/download/v1.13.8/sherpa-onnx-1.13.8.aar
# pinned: the build stops if the download is not exactly the artifact we reviewed
EXPECTED_SHA256=633c24321e06b1fe79feafa03ea16cbc0f8a286641e2da3559bac91bdb13bd96
ACTUAL_SHA256=$(sha256sum /tmp/sherpa.aar | cut -d' ' -f1)
if [ "${ACTUAL_SHA256}" != "${EXPECTED_SHA256}" ]; then
  echo "sherpa-onnx AAR checksum mismatch: expected ${EXPECTED_SHA256}, got ${ACTUAL_SHA256}" >&2
  rm -f /tmp/sherpa.aar
  exit 1
fi
rm -rf /tmp/sherpa-aar && mkdir /tmp/sherpa-aar && unzip -q /tmp/sherpa.aar -d /tmp/sherpa-aar
mkdir -p app/libs app/jniLibs/arm64-v8a
cp /tmp/sherpa-aar/classes.jar app/libs/sherpa-onnx-classes.jar
cp /tmp/sherpa-aar/jni/arm64-v8a/libonnxruntime.so /tmp/sherpa-aar/jni/arm64-v8a/libsherpa-onnx-jni.so app/jniLibs/arm64-v8a/
