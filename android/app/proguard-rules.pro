# Flutter & plugin keep rules for R8 release builds
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# ObjectBox JNI native bindings
-keep class io.objectbox.** { *; }
-dontwarn io.objectbox.**
