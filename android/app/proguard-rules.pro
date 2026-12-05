# Optional JPEG2000 decoder referenced by pdfbox-android; not shipped.
-dontwarn com.gemalto.jp2.**
# sherpa-onnx is called from native code (JNI) by class and field name.
-keep class com.k2fsa.sherpa.onnx.** { *; }
-keepclasseswithmembernames class * { native <methods>; }
# WorkManager and Room are created by reflection at app start (androidx.startup); R8 full mode must not rename or strip them.
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.impl.** { *; }
-keep class * extends androidx.startup.Initializer { *; }
-keep class androidx.startup.** { *; }
-keep class * extends androidx.work.ListenableWorker { <init>(...); }
-keep class com.instinct.relay.** { *; }

# ONNX Runtime Java API is called from native code by class and field name.
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
