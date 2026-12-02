#!/bin/sh
# Downloads the sherpa-onnx 1.13.8 Android library (used by the offline voices) into app/libs and app/jniLibs.
# Version 1.13.8 is used on purpose: it is the last release that still phonemizes Arabic with espeak-ng, which the Arabic models need.
set -e
cd "$(dirname "$0")/.."
curl -sL -o /tmp/sherpa.aar https://github.com/k2-fsa/sherpa-onnx/releases/download/v1.13.8/sherpa-onnx-1.13.8.aar
rm -rf /tmp/sherpa-aar && mkdir /tmp/sherpa-aar && unzip -q /tmp/sherpa.aar -d /tmp/sherpa-aar
mkdir -p app/libs app/jniLibs/arm64-v8a
cp /tmp/sherpa-aar/classes.jar app/libs/sherpa-onnx-classes.jar
cp /tmp/sherpa-aar/jni/arm64-v8a/libonnxruntime.so /tmp/sherpa-aar/jni/arm64-v8a/libsherpa-onnx-jni.so app/jniLibs/arm64-v8a/
