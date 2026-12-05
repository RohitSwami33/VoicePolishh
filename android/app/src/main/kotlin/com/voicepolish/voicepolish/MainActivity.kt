package com.voicepolish.voicepolish

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Intent
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val CHANNEL = "voicepolish/android"

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "overlayStatus" -> {
                    val manager = getSystemService(AccessibilityManager::class.java)
                    val component = ComponentName(this, DictationService::class.java)
                    val enabled = manager.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
                        .any { ComponentName.unflattenFromString(it.id) == component }
                    result.success(mapOf("accessibility" to enabled, "mic" to DictationService.micEnabled(this)))
                }
                "setFloatingMic" -> {
                    DictationService.setMicEnabled(this, call.arguments == true)
                    result.success(null)
                }
                "openAccessibility" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}

class DictationActivity : FlutterActivity() {
    private var handedOff = false
    private val session get() = intent.getLongExtra(DictationService.EXTRA_SESSION, 0)

    override fun getInitialRoute() = "/dictate"
    override fun getBackgroundMode() = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "finishDictation" -> {
                    val text = call.arguments as? String
                    if (text.isNullOrBlank()) {
                        result.error("EMPTY", "The transcript is empty", null)
                    } else {
                        handedOff = true
                        val service = DictationService.active
                        if (service != null) {
                            service.finishDictation(session, text)
                        } else {
                            getSystemService(ClipboardManager::class.java)
                                .setPrimaryClip(ClipData.newPlainText("Transcript", text))
                            Toast.makeText(this, R.string.transcript_copied_fallback, Toast.LENGTH_LONG).show()
                        }
                        result.success(null)
                        finish()
                    }
                }
                "closeDictation" -> {
                    result.success(null)
                    finish()
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        if (!handedOff && isFinishing) DictationService.active?.cancelDictation(session)
        super.onDestroy()
    }
}
