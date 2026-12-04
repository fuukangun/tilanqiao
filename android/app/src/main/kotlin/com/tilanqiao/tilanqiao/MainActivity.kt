package com.tilanqiao.tilanqiao

import android.content.res.Configuration
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import com.tilanqiao.tilanqiao.widget.WidgetBridge
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor

class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val CHANNEL = "com.tilanqiao.tilanqiao/privacy"
        private const val PREFS = "tilanqiao_privacy"
        private const val KEY_ENABLED = "privacy_mode_enabled"
    }

    private var secureEnabled = false
    private var coverView: View? = null
    private var biometricResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // 冷启动第一帧前先读镜像开关，避免业务内容在启动瞬间被截取。
        secureEnabled = getSharedPreferences(PREFS, MODE_PRIVATE)
            .getBoolean(KEY_ENABLED, false)
        super.onCreate(savedInstanceState)
        if (secureEnabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WidgetBridge.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecure" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        applySecure(enabled)
                        result.success(null)
                    }
                    "showCover" -> {
                        showCover()
                        result.success(null)
                    }
                    "hideCover" -> {
                        hideCover()
                        result.success(null)
                    }
                    "canAuthenticate" -> {
                        result.success(
                            BiometricManager.from(this)
                                .canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK)
                        )
                    }
                    "authenticate" -> {
                        val purpose = call.argument<String>("purpose") ?: "unlock"
                        authenticate(purpose, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun applySecure(enabled: Boolean) {
        secureEnabled = enabled
        getSharedPreferences(PREFS, MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ENABLED, enabled)
            .apply()
        if (enabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            hideCover()
        }
    }

    private fun showCover() {
        if (coverView != null) return
        val root = window.decorView as? ViewGroup ?: return
        val dark = (resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val background = if (dark) Color.parseColor("#18202E") else Color.WHITE
        val foreground = if (dark) Color.parseColor("#8E9AAB") else Color.parseColor("#98A2B0")

        val cover = FrameLayout(this).apply {
            setBackgroundColor(background)
            isClickable = true
        }
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        val icon = ImageView(this).apply {
            setImageResource(R.drawable.ic_eye_off)
        }
        val text = TextView(this).apply {
            text = "此应用内容已隐藏"
            textSize = 13f
            setTextColor(foreground)
            gravity = Gravity.CENTER
        }
        content.addView(
            icon,
            LinearLayout.LayoutParams(dp(56), dp(56))
        )
        content.addView(
            text,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(18) }
        )
        cover.addView(
            content,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            ).apply { gravity = Gravity.CENTER }
        )
        root.addView(
            cover,
            ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        )
        coverView = cover
    }

    private fun hideCover() {
        val cover = coverView ?: return
        (cover.parent as? ViewGroup)?.removeView(cover)
        coverView = null
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    private fun authenticate(purpose: String, result: MethodChannel.Result) {
        if (biometricResult != null) {
            result.error("BIOMETRIC_BUSY", "另一个指纹验证正在进行", null)
            return
        }
        biometricResult = result
        val executor: Executor = ContextCompat.getMainExecutor(this)
        val isReset = purpose == "reset"
        val prompt = BiometricPrompt(
            this,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(
                    authResult: BiometricPrompt.AuthenticationResult
                ) {
                    finishBiometric(null, null)
                }

                override fun onAuthenticationError(
                    errorCode: Int,
                    errString: CharSequence
                ) {
                    finishBiometric(mapError(errorCode), errString.toString())
                }

                override fun onAuthenticationFailed() {
                    // 系统会在弹窗内继续重试，这里不结束调用。
                }
            }
        )
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(if (isReset) "验证身份以重置密码" else "指纹解锁")
            .setSubtitle(if (isReset) "用于重置隐私密码" else "请触摸指纹传感器")
            .setNegativeButtonText(if (isReset) "取消" else "使用密码")
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK)
            .build()
        prompt.authenticate(info)
    }

    private fun finishBiometric(code: String?, message: String?) {
        val result = biometricResult ?: return
        biometricResult = null
        if (code == null) {
            result.success(true)
        } else {
            result.error(code, message, null)
        }
    }

    private fun mapError(errorCode: Int): String = when (errorCode) {
        BiometricPrompt.ERROR_NEGATIVE_BUTTON,
        BiometricPrompt.ERROR_USER_CANCELED,
        BiometricPrompt.ERROR_CANCELED -> "BIOMETRIC_CANCELED"

        BiometricPrompt.ERROR_LOCKOUT,
        BiometricPrompt.ERROR_LOCKOUT_PERMANENT -> "BIOMETRIC_LOCKOUT"

        BiometricPrompt.ERROR_NO_BIOMETRICS,
        BiometricPrompt.ERROR_HW_NOT_PRESENT,
        BiometricPrompt.ERROR_HW_UNAVAILABLE -> "BIOMETRIC_UNAVAILABLE"

        else -> "BIOMETRIC_FAILED"
    }

    override fun onPause() {
        if (secureEnabled) {
            // 先盖住内容，再放开 FLAG_SECURE，让系统快照拍到遮挡封面。
            showCover()
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onPause()
    }

    override fun onResume() {
        if (secureEnabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            // 遮挡层由 Dart 在确认当前页面安全后移除，避免解锁页出现前
            // 业务页面短暂露出。
        }
        super.onResume()
    }

    override fun onDestroy() {
        hideCover()
        finishBiometric("BIOMETRIC_CANCELED", "页面已关闭")
        super.onDestroy()
    }
}
