package com.tilanqiao.tilanqiao.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Dart ↔ 原生的小组件通道（`com.tilanqiao.tilanqiao/widget`）。
 *
 * 只暴露三个方法，全部**不抛异常**：桌面出问题就让 Dart 拿到 false / 0，
 * 记账流程继续走，绝不因为小组件把 App 拖崩。
 */
object WidgetBridge {

    private const val TAG = "PetWidget"

    /** 与 `lib/core/constants.dart` 的 `widgetChannelName` 保持一致。 */
    private const val CHANNEL = "com.tilanqiao.tilanqiao/widget"

    fun register(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "push" -> result.success(handlePush(activity, call))
                "count" -> result.success(BudgetPetWidget.instanceCount(activity))
                "requestPin" -> result.success(handleRequestPin(activity))
                else -> result.notImplemented()
            }
        }
    }

    /**
     * 保存快照并刷新桌面。
     *
     * 返回值语义：**是否至少刷新了一个实例**。
     * 桌面没有小组件时返回 false —— 这不是失败，只是没人在看，
     * Dart 侧据此可以跳过后续的重复推送。
     */
    private fun handlePush(activity: Activity, call: MethodCall): Boolean {
        return try {
            @Suppress("UNCHECKED_CAST")
            val map = call.arguments as? Map<String, Any?> ?: return false
            val snapshot = WidgetSnapshot.fromMap(map) ?: run {
                Log.w(TAG, "push rejected: schema mismatch")
                return false
            }
            WidgetSnapshot.save(activity, snapshot)
            BudgetPetWidget.refreshAll(activity) > 0
        } catch (error: Throwable) {
            Log.w(TAG, "push failed", error)
            false
        }
    }

    /**
     * 拉起系统「添加小组件」流程（API 26+）。
     *
     * 返回 false 表示系统不支持（< 26 或桌面不支持 pin），
     * 调用方应回退到图文引导，而不是给用户一个点了没反应的按钮。
     */
    private fun handleRequestPin(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val manager = AppWidgetManager.getInstance(activity)
            if (!manager.isRequestPinAppWidgetSupported) return false
            val provider = ComponentName(activity, BudgetPetWidget::class.java)
            manager.requestPinAppWidget(provider, null, null)
        } catch (error: Throwable) {
            Log.w(TAG, "requestPin failed", error)
            false
        }
    }
}
