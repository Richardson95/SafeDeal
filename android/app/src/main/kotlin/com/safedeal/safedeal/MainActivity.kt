package com.safedeal.safedeal

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * SafeDeal's Android host.
 *
 * Extends [FlutterFragmentActivity], not the default `FlutterActivity`.
 * `local_auth` shows the system prompt via `BiometricPrompt`, which is a
 * `DialogFragment` and therefore requires a `FragmentActivity` host. On a plain
 * `FlutterActivity` it throws at runtime — meaning app-lock would fail on
 * exactly the devices it exists to protect. This is a silent, easily-missed
 * requirement, so it is load-bearing: do not change the superclass.
 */
class MainActivity : FlutterFragmentActivity() {

    private companion object {
        const val CHANNEL = "ng.safedeal/screen_guard"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enable" -> {
                        applySecureFlag(true)
                        result.success(null)
                    }
                    "disable" -> {
                        applySecureFlag(false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * FLAG_SECURE marks the window's contents as secure: screenshots fail,
     * screen recordings capture a black frame, the recents thumbnail is
     * blanked, and the window is not mirrored to non-secure displays.
     *
     * Must be applied on the UI thread — MethodChannel handlers already run
     * there, so no explicit post is needed.
     */
    private fun applySecureFlag(enabled: Boolean) {
        if (enabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}
