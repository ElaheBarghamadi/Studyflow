# Flutter / drift (sqlite3) release rules.
# sqlite3_flutter_libs ships a native library, but drift's ffi bindings are
# looked up by name, so keep them when R8 rewrites the app.
-keep class org.sqlite.** { *; }
-keep class com.tekartik.sqflite.** { *; }
-dontwarn org.sqlite.**
-keepclasseswithmembernames class * {
    native <methods>;
}
