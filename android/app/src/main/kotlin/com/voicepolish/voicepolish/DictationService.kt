package com.voicepolish.voicepolish

import android.accessibilityservice.AccessibilityService
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.content.res.ColorStateList
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.text.InputType
import android.view.Gravity
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import android.widget.ImageButton
import android.widget.Toast

class DictationService : AccessibilityService() {
    private val handler = Handler(Looper.getMainLooper())
    private val windowManager by lazy { getSystemService(WindowManager::class.java) }
    private var button: ImageButton? = null
    private var buttonTop = -1
    private var target: AccessibilityNodeInfo? = null
    private var session = 0L
    private var updateScheduled = false

    override fun onServiceConnected() {
        active = this
        refreshOverlay()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        if (updateScheduled) return
        updateScheduled = true
        handler.postDelayed({
            updateScheduled = false
            refreshOverlay()
        }, 75)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        hideOverlay()
        refreshOverlay()
    }

    override fun onInterrupt() {
        clearSession()
    }

    override fun onDestroy() {
        active = null
        handler.removeCallbacksAndMessages(null)
        target = null
        hideOverlay()
        super.onDestroy()
    }

    internal fun refreshOverlay() {
        if (!micEnabled(this) || target != null || !speechSourceReady()) {
            hideOverlay()
            return
        }
        val keyboard = windows.firstOrNull { it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD }
        if (keyboard == null || focusedEditor() == null) {
            hideOverlay()
            return
        }
        val bounds = Rect().also(keyboard::getBoundsInScreen)
        if (bounds.isEmpty) {
            hideOverlay()
            return
        }
        val top = (bounds.top - dp(64)).coerceAtLeast(dp(44))
        val params = WindowManager.LayoutParams(
            dp(52), dp(52), WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(12)
            y = top
            title = "VoicePolish floating microphone"
            if (Build.VERSION.SDK_INT >= 30) fitInsetsTypes = 0
        }
        val shown = button
        if (shown != null) {
            if (buttonTop != top) windowManager.updateViewLayout(shown, params)
        } else {
            val mic = ImageButton(this).apply {
                contentDescription = getString(R.string.floating_mic)
                tooltipTextCompat(getString(R.string.floating_mic))
                setImageResource(R.drawable.ic_floating_mic)
                setColorFilter(0xff10271f.toInt())
                background = RippleDrawable(
                    ColorStateList.valueOf(0x33000000),
                    GradientDrawable().apply {
                        shape = GradientDrawable.OVAL
                        setColor(0xffa6ecd6.toInt())
                        setStroke(dp(1), 0xff497e6d.toInt())
                    },
                    null,
                )
                elevation = dp(6).toFloat()
                setOnClickListener { startDictation() }
            }
            windowManager.addView(mic, params)
            button = mic
        }
        buttonTop = top
    }

    private fun ImageButton.tooltipTextCompat(label: String) {
        if (Build.VERSION.SDK_INT >= 26) tooltipText = label
    }

    private fun startDictation() {
        if (!micEnabled(this) || target != null || windows.none { it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD }) return
        target = focusedEditor() ?: return
        session = SystemClock.elapsedRealtime()
        hideOverlay()
        try {
            startActivity(Intent(this, DictationActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                putExtra(EXTRA_SESSION, session)
            })
        } catch (error: RuntimeException) {
            android.util.Log.w("VoicePolish", "Could not open dictation", error)
            Toast.makeText(this, R.string.dictation_start_failed, Toast.LENGTH_SHORT).show()
            clearSession()
        }
    }

    fun finishDictation(request: Long, text: String) {
        if (request != session || target == null) {
            copyTranscript(text)
            return
        }
        val deadline = SystemClock.elapsedRealtime() + 2200
        handler.postDelayed({ pasteWhenFocused(request, text, deadline) }, 110)
    }

    fun cancelDictation(request: Long) {
        if (request == session) clearSession()
    }

    private fun pasteWhenFocused(request: Long, text: String, deadline: Long) {
        val original = target ?: return
        if (request != session) return
        val editor = focusedEditor()
        if (editor != null && sameEditor(original, editor) && insertAtCursor(editor, text)) {
            clearSession()
            return
        }
        if (SystemClock.elapsedRealtime() >= deadline) {
            copyTranscript(text)
            clearSession()
            return
        }
        handler.postDelayed({ pasteWhenFocused(request, text, deadline) }, 110)
    }

    private fun sameEditor(original: AccessibilityNodeInfo, current: AccessibilityNodeInfo): Boolean {
        if (original == current) return true
        val id = original.viewIdResourceName ?: return false
        if (original.windowId != current.windowId || original.packageName != current.packageName ||
            original.className != current.className || id != current.viewIdResourceName) return false
        return Rect().also(original::getBoundsInScreen) == Rect().also(current::getBoundsInScreen)
    }

    private fun insertAtCursor(editor: AccessibilityNodeInfo, text: String): Boolean {
        if (Build.VERSION.SDK_INT >= 33) {
            val method = inputMethod
            val connection = method?.currentInputConnection
            if (connection != null && method.currentInputEditorInfo?.packageName == editor.packageName?.toString()) {
                connection.commitText(text, 1, null)
                return true
            }
        }

        if (replaceSelection(editor, text)) return true
        val canPaste = editor.actionList.any { it.id == AccessibilityNodeInfo.ACTION_PASTE }
        if (!canPaste) return false
        getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("Transcript", text))
        return editor.performAction(AccessibilityNodeInfo.ACTION_PASTE)
    }

    private fun replaceSelection(editor: AccessibilityNodeInfo, transcript: String): Boolean {
        if (editor.className?.toString() != "android.widget.EditText" ||
            editor.actionList.none { it.id == AccessibilityNodeInfo.ACTION_SET_TEXT }) return false
        val value = if (Build.VERSION.SDK_INT >= 26 && editor.isShowingHintText) "" else editor.text?.toString().orEmpty()
        val start = editor.textSelectionStart
        val end = editor.textSelectionEnd
        if (start !in 0..value.length || end !in 0..value.length) return false
        val insertion = minOf(start, end)
        val content = value.replaceRange(insertion, maxOf(start, end), transcript)
        val args = Bundle().apply { putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, content) }
        if (!editor.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)) return false
        val cursor = insertion + transcript.length
        editor.performAction(AccessibilityNodeInfo.ACTION_SET_SELECTION, Bundle().apply {
            putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_START_INT, cursor)
            putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_END_INT, cursor)
        })
        return true
    }

    private fun copyTranscript(text: String) {
        getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("Transcript", text))
        Toast.makeText(this, R.string.transcript_copied_fallback, Toast.LENGTH_LONG).show()
    }

    private fun focusedEditor(): AccessibilityNodeInfo? {
        val appWindow = windows.firstOrNull {
            it.type == AccessibilityWindowInfo.TYPE_APPLICATION && it.isFocused
        }
        val root = appWindow?.root ?: rootInActiveWindow
        val editor = root?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT) ?: return null
        val editorPackage = editor.packageName?.toString() ?: return null
        if (!editor.isEditable || !editor.isEnabled || !editor.isVisibleToUser ||
            editorPackage == packageName || editor.isPassword || passwordInput(editor.inputType)) return null
        return editor
    }

    private fun speechSourceReady(): Boolean {
        val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
        if (prefs.getBoolean("flutter.use_groq_asr", false)) return true
        val id = prefs.getString("flutter.voice_model", "parakeet-v3")
        if (id != "parakeet-v3" && id != "qwen3-asr") return false
        return java.io.File(filesDir, "voice-models/$id/.ready").isFile
    }

    private fun passwordInput(inputType: Int): Boolean {
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        return when (inputType and InputType.TYPE_MASK_CLASS) {
            InputType.TYPE_CLASS_NUMBER -> variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD
            InputType.TYPE_CLASS_TEXT -> variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD
            else -> false
        }
    }

    private fun clearSession() {
        target = null
        session = 0L
        refreshOverlay()
    }

    private fun hideOverlay() {
        button?.let(windowManager::removeView)
        button = null
        buttonTop = -1
    }

    private fun dp(value: Int) = (value * resources.displayMetrics.density + 0.5f).toInt()

    companion object {
        const val EXTRA_SESSION = "dictationSession"
        private const val PREFS = "dictation"
        private const val MIC_ENABLED = "floatingMicEnabled"

        fun micEnabled(context: Context) = context.getSharedPreferences(PREFS, MODE_PRIVATE)
            .getBoolean(MIC_ENABLED, false)

        fun setMicEnabled(context: Context, enabled: Boolean) {
            context.getSharedPreferences(PREFS, MODE_PRIVATE).edit().putBoolean(MIC_ENABLED, enabled).apply()
            active?.refreshOverlay()
        }

        var active: DictationService? = null
            private set
    }
}
