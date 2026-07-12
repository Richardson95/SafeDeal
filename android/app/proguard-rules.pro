# SafeDeal — R8/ProGuard rules for release builds.
#
# Minification is on in release: it shrinks the APK and, more importantly,
# strips readable class and method names, which raises the cost of reverse
# engineering the client. It is obfuscation, not security — assume a determined
# attacker reads it anyway, and never put a secret in the binary.

# Flutter's embedding is reached reflectively by the engine.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.embedding.** { *; }

# The engine's PlayStoreDeferredComponentManager references Play Core, which we
# do not depend on because SafeDeal ships as a single, non-deferred module.
# R8 sees the dangling references and hard-fails without this. Suppressing is
# correct rather than lazy: the code path is unreachable, and pulling in Play
# Core just to satisfy the verifier would add a dependency for nothing.
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**

# Our MethodChannel host. The engine instantiates it by name from the manifest.
-keep class com.safedeal.safedeal.MainActivity { *; }

# androidx.biometric (local_auth) — BiometricPrompt callbacks are invoked
# reflectively by the framework.
-keep class androidx.biometric.** { *; }

# Tink, the crypto library behind EncryptedSharedPreferences. Its key managers
# are registered by reflection; stripping them breaks secure storage at runtime
# in release only — the nastiest possible failure mode.
-keep class com.google.crypto.tink.** { *; }
-keepclassmembers class * extends com.google.crypto.tink.KeyManager { *; }
-dontwarn com.google.crypto.tink.**
-dontwarn javax.annotation.**

# Strip every log call from release binaries. Prevents an accidental
# Log.d("token", accessToken) from ever reaching a user's logcat.
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
    public static *** i(...);
}
