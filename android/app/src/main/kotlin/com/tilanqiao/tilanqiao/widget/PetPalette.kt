package com.tilanqiao.tilanqiao.widget

import android.content.Context
import androidx.core.content.ContextCompat
import com.tilanqiao.tilanqiao.R

/**
 * 阶段 / 颜色档 → 资源查表。
 *
 * 只做「名字到资源 id」的映射，不参与任何计算 —— 阶段与颜色档都由 Dart 算好，
 * 原生若自行推导，必然与 App 内口径漂移。
 */
object PetPalette {

    /**
     * 阶段 → 猫的 drawable。越界一律回退到未设置态，不崩溃。
     *
     * 这里**只看阶段**：金额是否隐藏不影响猫的形象。
     * 曾经的「隐私态换蒙眼猫」被废弃——它会把这 5 档体型差异全抹平成同一张图，
     * 而体型正是小组件最该传达的预警信号。
     */
    fun drawableFor(stage: Int): Int = when (stage) {
        0 -> R.drawable.pet_stage_0
        1 -> R.drawable.pet_stage_1
        2 -> R.drawable.pet_stage_2
        3 -> R.drawable.pet_stage_3
        4 -> R.drawable.pet_stage_4
        5 -> R.drawable.pet_stage_5
        else -> R.drawable.pet_unset
    }

    /** 颜色档 → 强调色。用于百分比、进度条填充与撑爆金额。 */
    fun accentColor(context: Context, tone: String): Int = ContextCompat.getColor(
        context,
        when (tone) {
            WidgetSnapshot.TONE_AMBER -> R.color.widget_amber
            WidgetSnapshot.TONE_RED -> R.color.widget_exp
            else -> R.color.widget_brand
        }
    )

    /** 2×2 金额行的取色：撑爆用红、未设置用 muted、其余用墨色。 */
    fun amountColor(context: Context, snapshot: WidgetSnapshot): Int = ContextCompat.getColor(
        context,
        when {
            snapshot.isUnset -> R.color.widget_muted
            snapshot.isBurst -> R.color.widget_exp
            else -> R.color.widget_ink
        }
    )

    /** 进度条填充色，与百分比同色。 */
    fun barColor(context: Context, snapshot: WidgetSnapshot): Int =
        accentColor(context, snapshot.colorTone)
}
