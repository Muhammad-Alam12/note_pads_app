package com.muhammadalam.note_pads_app

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var pendingText: String? = null
    private var pendingAction: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingText = sharedText(intent)
        pendingAction = widgetAction(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "notepads/share").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSharedText" -> {
                        result.success(pendingText)
                        pendingText = null
                    }
                    "getAction" -> {
                        result.success(pendingAction)
                        pendingAction = null
                    }
                    "updateWidget" -> {
                        @Suppress("UNCHECKED_CAST")
                        val data = call.arguments as? Map<String, Any?> ?: emptyMap()
                        QuickWidget.save(applicationContext, data)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        sharedText(intent)?.let { channel?.invokeMethod("onShared", it) }
        widgetAction(intent)?.let { channel?.invokeMethod("onAction", it) }
    }

    private fun widgetAction(intent: Intent?): String? {
        val a = intent?.action ?: return null
        return if (a.startsWith("notepads.")) a.removePrefix("notepads.") else null
    }

    private fun sharedText(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_SEND) return null
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
        val text = intent.getStringExtra(Intent.EXTRA_TEXT) ?: return null
        return if (!subject.isNullOrBlank() && !text.contains(subject)) "$subject\n$text" else text
    }
}
