package com.tilanqiao.tilanqiao.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.tilanqiao.tilanqiao.MainActivity
import com.tilanqiao.tilanqiao.R
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 小组件的**唯一**渲染入口。
 *
 * 约定：所有数据来自 [WidgetSnapshot]，这里不做任何业务计算，
 * 只负责「选布局 → 填字段 → 挂点击」。
 *
 * 两套布局的字段分工不同，**不能用同一套 id**：
 * - 2×2：主数字是百分比，金额在底部一行；
 * - 4×2：主数字是体重，百分比退成小字配角。
 * 因此 `pet_percent` / `pet_weight` 只存在于紧凑布局，
 * `pet_weight_big` / `pet_percent_small` 只存在于宽版布局。
 */
object PetRenderer {

    /** 实测可用宽度小于该值走 2×2 紧凑布局。 */
    private const val COMPACT_MAX_WIDTH_DP = 180

    /** 渲染。`options` 为 null 时按紧凑布局处理（最保守，不会溢出）。 */
    fun render(
        context: Context,
        snapshot: WidgetSnapshot?,
        options: Bundle?,
    ): RemoteViews {
        val wide = isWide(options)
        val layout = if (wide) R.layout.widget_pet_wide else R.layout.widget_pet_compact
        val views = RemoteViews(context.packageName, layout)

        val effective = resolveSnapshot(snapshot)
        if (effective == null) {
            bindSkeleton(context, views, wide)
        } else {
            bind(context, views, effective, wide)
        }

        views.setOnClickPendingIntent(R.id.pet_root, launchPendingIntent(context))
        return views
    }

    /**
     * 快照的「生效版本」：
     * - null → 返回 null，渲染骨架
     * - 月份与当前不一致 → 转成跨月降级态，绝不把上个月的死猫画在桌面上
     *
     * 这里只做**日期比较**，不读数据库——闹钟醒来时 App 可能都没启动过。
     */
    private fun resolveSnapshot(snapshot: WidgetSnapshot?): WidgetSnapshot? {
        if (snapshot == null) return null
        val current = SimpleDateFormat("yyyy-MM", Locale.US).format(Date())
        if (snapshot.monthKey == current) return snapshot
        return snapshot.copy(
            monthKey = current,
            stage = WidgetSnapshot.UNSET_STAGE,
            ratioPermille = 0,
            percentText = "未设置",
            weightText = "",
            titleText = "本月口粮",
            primaryText = "新的一月",
            secondaryText = "点我投喂",
            compactTag = "",
            compactAmount = "点我投喂",
            colorTone = WidgetSnapshot.TONE_BLUE,
        )
    }

    private fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        wide: Boolean,
    ) {
        views.setImageViewResource(R.id.pet_image, PetPalette.drawableFor(snapshot.stage))
        // 锁只标注「这个金额被藏了」，不是「整张卡处于隐私态」。
        // 未设置态本来就没有金额，不显示锁。
        views.setViewVisibility(
            R.id.pet_lock,
            if (snapshot.amountHidden && !snapshot.isUnset) View.VISIBLE else View.GONE,
        )
        if (wide) {
            bindWide(context, views, snapshot)
        } else {
            bindCompact(context, views, snapshot)
        }
    }

    /** 2×2：猫 + 百分比(主) + 体重(次) + 金额行。 */
    private fun bindCompact(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
    ) {
        val accent = PetPalette.accentColor(context, snapshot.colorTone)
        val muted = context.getColorCompat(R.color.widget_muted)

        // 跨月降级与未设置共用 stage=-1，但百分比文案不同（未设置 vs 未设置），
        // 区别只在金额行的引导语，所以这里不需要额外分支。
        val unset = snapshot.isUnset
        views.setTextViewText(R.id.pet_percent, snapshot.percentText)
        views.setTextColor(R.id.pet_percent, if (unset) muted else accent)

        val hasWeight = !unset && snapshot.weightText.isNotEmpty()
        views.setViewVisibility(R.id.pet_weight, if (hasWeight) View.VISIBLE else View.GONE)
        if (hasWeight) {
            views.setTextViewText(R.id.pet_weight, "· ${snapshot.weightText}")
        }

        val hasTag = !unset && snapshot.compactTag.isNotEmpty()
        views.setViewVisibility(R.id.pet_amount_tag, if (hasTag) View.VISIBLE else View.GONE)
        if (hasTag) {
            views.setTextViewText(R.id.pet_amount_tag, snapshot.compactTag)
        }
        views.setTextViewText(R.id.pet_amount, snapshot.compactAmount)
        views.setTextColor(R.id.pet_amount, PetPalette.amountColor(context, snapshot))
    }

    /** 4×2：标题 + 体重(主) + 已用百分比(次) + 进度条 + 主文案 + 副文案。 */
    private fun bindWide(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
    ) {
        val accent = PetPalette.accentColor(context, snapshot.colorTone)
        val muted = context.getColorCompat(R.color.widget_muted)
        val unset = snapshot.isUnset

        views.setTextViewText(R.id.pet_title, snapshot.titleText)

        // 主数字是体重；未设置态没有体重，退回显示「未设置」，避免留一块空白。
        val hasWeight = !unset && snapshot.weightText.isNotEmpty()
        views.setTextViewText(
            R.id.pet_weight_big,
            if (hasWeight) snapshot.weightText else snapshot.percentText,
        )
        views.setTextColor(R.id.pet_weight_big, if (unset) muted else accent)

        views.setTextViewText(
            R.id.pet_percent_small,
            if (unset) "" else "已用 ${snapshot.percentText}",
        )

        views.setProgressBar(R.id.pet_bar, 100, snapshot.barPercent, false)
        // API 31+ 才能通过 RemoteViews 改进度条 tint；低版本保持 XML 里的品牌蓝。
        // 已知降级：进度条颜色不随阶段变，但百分比数字与副文案仍变色。
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorStateList(
                R.id.pet_bar,
                "setProgressTintList",
                ColorStateList.valueOf(accent),
            )
        }

        views.setTextViewText(R.id.pet_primary, snapshot.primaryText)
        views.setTextViewText(R.id.pet_secondary, snapshot.secondaryText)
        views.setTextColor(R.id.pet_secondary, if (unset) muted else accent)
    }

    /** 无快照时渲染骨架：中性灰、占位符，绝不显示 0% 误导用户。 */
    private fun bindSkeleton(context: Context, views: RemoteViews, wide: Boolean) {
        val muted = context.getColorCompat(R.color.widget_muted)
        views.setImageViewResource(R.id.pet_image, R.drawable.pet_unset)
        views.setViewVisibility(R.id.pet_lock, View.GONE)

        if (wide) {
            views.setTextViewText(R.id.pet_title, "本月口粮")
            views.setTextViewText(R.id.pet_weight_big, "—")
            views.setTextColor(R.id.pet_weight_big, muted)
            views.setTextViewText(R.id.pet_percent_small, "")
            views.setProgressBar(R.id.pet_bar, 100, 0, false)
            views.setTextViewText(R.id.pet_primary, "暂时无法更新")
            views.setTextViewText(R.id.pet_secondary, "")
        } else {
            views.setTextViewText(R.id.pet_percent, "—")
            views.setTextColor(R.id.pet_percent, muted)
            views.setViewVisibility(R.id.pet_weight, View.GONE)
            views.setViewVisibility(R.id.pet_amount_tag, View.GONE)
            views.setTextViewText(R.id.pet_amount, "—")
            views.setTextColor(R.id.pet_amount, muted)
        }
    }

    /**
     * 用最小宽度判断走哪套布局。
     *
     * 用 `OPTION_APPWIDGET_MIN_WIDTH` 而不是 maxWidth：Launcher 在「添加预览」时
     * 也可能给一组值，取最小值能保证预览与实际摆放都不溢出。
     */
    private fun isWide(options: Bundle?): Boolean {
        val minWidth = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
        return minWidth >= COMPACT_MAX_WIDTH_DP
    }

    private fun launchPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_WIDGET_CLICK
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    const val ACTION_WIDGET_CLICK = "com.tilanqiao.tilanqiao.WIDGET_CLICK"
}

/** ContextCompat.getColor 的等价物，避免在 object 里到处 import。 */
private fun Context.getColorCompat(resId: Int): Int =
    androidx.core.content.ContextCompat.getColor(this, resId)
