package com.tilanqiao.tilanqiao.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import java.util.Calendar

/**
 * 跨月兜底。
 *
 * 小组件的数据靠 App 主动推送；用户整月不开 App 时，桌面会一直停在上个月的画面上
 * （可能是上个月那只撑爆的猫）。这里排一个每天 00:05 的闹钟，醒来后只做一件事：
 * 重新渲染 —— [PetRenderer.resolveSnapshot] 发现月份对不上会自动降级成「新的一月」。
 *
 * 故意用 `set` 而不是 `setInexactRepeating`：重复闹钟在 Doze 下延迟会累积，
 * 每次收到后再排下一次，时间点更可控。
 */
class MonthTickReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_MONTH_TICK) return
        try {
            BudgetPetWidget.refreshAll(context)
        } catch (error: Throwable) {
            Log.w(TAG, "month tick refresh failed", error)
        }
        // 闹钟是一次性的，无论上面成功与否都要续上，否则跨月兜底只生效一次。
        schedule(context)
    }

    companion object {
        private const val TAG = "PetWidget"
        private const val ACTION_MONTH_TICK = "com.tilanqiao.tilanqiao.WIDGET_MONTH_TICK"
        private const val REQUEST_CODE = 7301

        /** 每天 00:05 触发：留 5 分钟给「月底最后一笔」落库，避免跨月瞬间读到旧数据。 */
        private const val TRIGGER_HOUR = 0
        private const val TRIGGER_MINUTE = 5

        /** 排下一次跨月检查。没有小组件实例时直接跳过，不占系统闹钟配额。 */
        fun schedule(context: Context) {
            if (BudgetPetWidget.instanceCount(context) == 0) {
                cancel(context)
                return
            }
            val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val pending = pendingIntent(context)
            val triggerAt = nextTriggerAt()
            try {
                // 不精确闹钟：不需要唤醒设备，系统可在维护窗口内合并执行。
                manager.setAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pending)
            } catch (error: Throwable) {
                Log.w(TAG, "schedule month tick failed", error)
            }
        }

        fun cancel(context: Context) {
            val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            try {
                manager.cancel(pendingIntent(context))
            } catch (error: Throwable) {
                Log.w(TAG, "cancel month tick failed", error)
            }
        }

        private fun nextTriggerAt(): Long {
            val calendar = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, TRIGGER_HOUR)
                set(Calendar.MINUTE, TRIGGER_MINUTE)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            return calendar.timeInMillis
        }

        private fun pendingIntent(context: Context): PendingIntent {
            val intent = Intent(context, MonthTickReceiver::class.java).apply {
                action = ACTION_MONTH_TICK
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
        }
    }
}
