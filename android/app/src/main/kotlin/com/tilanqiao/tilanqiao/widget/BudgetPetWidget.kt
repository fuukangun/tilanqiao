package com.tilanqiao.tilanqiao.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Bundle
import android.util.Log

/**
 * 「橘座 · 本月口粮」小组件 Provider。
 *
 * 只有一个 Provider，2×2 与 4×2 靠**运行时可用宽度**选布局，
 * 避免桌面选择器里出现两个几乎一样的条目。
 */
class BudgetPetWidget : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val snapshot = WidgetSnapshot.load(context)
        appWidgetIds.forEach { id ->
            val options = appWidgetManager.getAppWidgetOptions(id)
            appWidgetManager.updateAppWidget(
                id,
                PetRenderer.render(context, snapshot, options),
            )
        }
        MonthTickReceiver.schedule(context)
    }

    /** 用户拉伸尺寸：同一实例切换 2×2 / 4×2。 */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        val snapshot = WidgetSnapshot.load(context)
        appWidgetManager.updateAppWidget(
            appWidgetId,
            PetRenderer.render(context, snapshot, newOptions),
        )
    }

    override fun onEnabled(context: Context) {
        // 第一个实例被添加：排上每日兜底检查，保证跨月能自己醒过来。
        MonthTickReceiver.schedule(context)
    }

    override fun onDisabled(context: Context) {
        MonthTickReceiver.cancel(context)
    }

    companion object {
        private const val TAG = "PetWidget"

        /**
         * 刷新桌面上的所有实例。
         *
         * 返回被刷新的实例数；0 表示桌面没有小组件（不是错误）。
         * 任何异常都吞掉——桌面异常不能影响记账。
         */
        fun refreshAll(context: Context): Int {
            return try {
                val manager = AppWidgetManager.getInstance(context)
                val component = ComponentName(context, BudgetPetWidget::class.java)
                val ids = manager.getAppWidgetIds(component)
                if (ids.isEmpty()) return 0
                val snapshot = WidgetSnapshot.load(context)
                ids.forEach { id ->
                    val options = manager.getAppWidgetOptions(id)
                    manager.updateAppWidget(
                        id,
                        PetRenderer.render(context, snapshot, options),
                    )
                }
                ids.size
            } catch (error: Throwable) {
                Log.w(TAG, "refreshAll failed", error)
                0
            }
        }

        /** 当前桌面上的实例数。 */
        fun instanceCount(context: Context): Int = try {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, BudgetPetWidget::class.java)
            manager.getAppWidgetIds(component).size
        } catch (error: Throwable) {
            0
        }

        /** 系统是否支持「一键添加」小组件（API 26+）。 */
        fun canRequestPin(context: Context): Boolean = try {
            AppWidgetManager.getInstance(context).isRequestPinAppWidgetSupported
        } catch (error: Throwable) {
            false
        }
    }
}
