# Fixilex Technician R8/ProGuard rules (security audit #32).
# Release builds enable isMinifyEnabled + isShrinkResources in
# android/app/build.gradle.kts and load this file. The Flutter engine and
# most plugins ship their own consumer rules; the keeps below are the
# standard Flutter essentials so embedding/plugin classes are not stripped
# or renamed out from under the engine.
#
# IMPORTANT: R8 output MUST be smoke-tested on a real device (staff login,
# job queue, stage advance, photo upload) before any distribution, and the
# mapping file (build/app/outputs/mapping/release/mapping.txt) must be kept
# for every released versionCode so crash traces can be de-obfuscated.

# Flutter embedding / engine / plugin registration
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Flutter deferred components / Play Core (optional Play Feature Delivery)
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**

# Keep annotations/signatures plugins rely on at runtime, and line numbers
# for readable (de-obfuscated) crash reports.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# Common optional-dependency warnings from networking/crypto plugins.
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
