# Optional JPEG2000 decoder referenced by pdfbox-android; not shipped.
-dontwarn com.gemalto.jp2.**
# sherpa-onnx is called from native code (JNI) by class and field name.
-keep class com.k2fsa.sherpa.onnx.** { *; }
-keepclasseswithmembernames class * { native <methods>; }
