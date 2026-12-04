package com.tilanqiao.tilanqiao.widget

import android.content.Context
import android.util.Log

/**
 * 桌面小组件快照。
 *
 * 所有文案都由 Dart 侧算好，原生只做 setText —— 金额格式化（千分位、两位小数 vs 整数）
 * 在 Dart 已有实现，原生重写一遍必然产生口径分裂。
 *
 * 字段与 `lib/data/widget_snapshot.dart` 的 `toMap()` 一一对应。
 */
data class WidgetSnapshot(
    val schema: Int,
    val monthKey: String,
    val stage: Int,
    val ratioPermille: Int,
    val percentText: String,
    val weightText: String,
    val titleText: String,
    val primaryText: String,
    val secondaryText: String,
    val compactTag: String,
    val compactAmount: String,
    val colorTone: String,
    val amountHidden: Boolean,
    val copyStyle: String,
    val updatedAt: Long,
) {

    /** 阶段是否为「未设置」。 */
    val isUnset: Boolean get() = stage < 0

    /** 阶段是否为「撑爆」。 */
    val isBurst: Boolean get() = stage >= BURST_STAGE

    /** 进度条宽度（0..100）。超支封顶 100，避免溢出卡片。 */
    val barPercent: Int get() = (ratioPermille / 10).coerceIn(0, 100)

    /**
     * 把越界字段夹回合法范围。
     *
     * 外部写入、旧版本快照、Dart 侧 bug 都可能产生越界值；
     * 夹取而不是抛异常，保证桌面永远能画出东西。
     */
    fun sanitized(): WidgetSnapshot = copy(
        stage = stage.coerceIn(UNSET_STAGE, BURST_STAGE),
        ratioPermille = ratioPermille.coerceIn(0, 1000),
        colorTone = if (colorTone in VALID_TONES) colorTone else TONE_BLUE,
    )

    companion object {
        private const val TAG = "PetWidget"

        const val SCHEMA = 2
        const val UNSET_STAGE = -1
        const val BURST_STAGE = 5

        const val TONE_BLUE = "blue"
        const val TONE_AMBER = "amber"
        const val TONE_RED = "red"
        val VALID_TONES = setOf(TONE_BLUE, TONE_AMBER, TONE_RED)

        private const val PREFS = "pet_widget_prefs"
        private val MONTH_KEY = Regex("^\\d{4}-(0[1-9]|1[0-2])$")

        private const val K_SCHEMA = "schema"
        private const val K_MONTH = "monthKey"
        private const val K_STAGE = "stage"
        private const val K_RATIO = "ratioPermille"
        private const val K_PERCENT = "percentText"
        private const val K_WEIGHT = "weightText"
        private const val K_TITLE = "titleText"
        private const val K_PRIMARY = "primaryText"
        private const val K_SECONDARY = "secondaryText"
        private const val K_COMPACT_TAG = "compactTag"
        private const val K_COMPACT_AMOUNT = "compactAmount"
        private const val K_TONE = "colorTone"
        private const val K_AMOUNT_HIDDEN = "amountHidden"
        private const val K_COPY = "copyStyle"
        private const val K_UPDATED = "updatedAt"

        /** 从 Dart 传来的 Map 构造。schema 不匹配时返回 null。 */
        fun fromMap(map: Map<String, Any?>): WidgetSnapshot? {
            val schema = (map[K_SCHEMA] as? Number)?.toInt() ?: return null
            if (schema != SCHEMA) return null
            val month = map[K_MONTH] as? String ?: return null
            if (!MONTH_KEY.matches(month)) return null
            return WidgetSnapshot(
                schema = schema,
                monthKey = month,
                stage = (map[K_STAGE] as? Number)?.toInt() ?: UNSET_STAGE,
                ratioPermille = (map[K_RATIO] as? Number)?.toInt() ?: 0,
                percentText = map[K_PERCENT] as? String ?: "",
                weightText = map[K_WEIGHT] as? String ?: "",
                titleText = map[K_TITLE] as? String ?: "",
                primaryText = map[K_PRIMARY] as? String ?: "",
                secondaryText = map[K_SECONDARY] as? String ?: "",
                compactTag = map[K_COMPACT_TAG] as? String ?: "",
                compactAmount = map[K_COMPACT_AMOUNT] as? String ?: "",
                colorTone = map[K_TONE] as? String ?: TONE_BLUE,
                amountHidden = map[K_AMOUNT_HIDDEN] as? Boolean ?: false,
                copyStyle = map[K_COPY] as? String ?: "playful",
                updatedAt = (map[K_UPDATED] as? Number)?.toLong() ?: 0L,
            ).sanitized()
        }

        /** 读本地快照。缺失、损坏或 schema 不匹配都返回 null（渲染骨架）。 */
        fun load(context: Context): WidgetSnapshot? {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val schema = prefs.getInt(K_SCHEMA, -1)
            if (schema != SCHEMA) {
                if (schema != -1) Log.w(TAG, "snapshot schema mismatch: $schema")
                return null
            }
            val month = prefs.getString(K_MONTH, null) ?: return null
            if (!MONTH_KEY.matches(month)) return null
            return WidgetSnapshot(
                schema = schema,
                monthKey = month,
                stage = prefs.getInt(K_STAGE, UNSET_STAGE),
                ratioPermille = prefs.getInt(K_RATIO, 0),
                percentText = prefs.getString(K_PERCENT, "") ?: "",
                weightText = prefs.getString(K_WEIGHT, "") ?: "",
                titleText = prefs.getString(K_TITLE, "") ?: "",
                primaryText = prefs.getString(K_PRIMARY, "") ?: "",
                secondaryText = prefs.getString(K_SECONDARY, "") ?: "",
                compactTag = prefs.getString(K_COMPACT_TAG, "") ?: "",
                compactAmount = prefs.getString(K_COMPACT_AMOUNT, "") ?: "",
                colorTone = prefs.getString(K_TONE, TONE_BLUE) ?: TONE_BLUE,
                amountHidden = prefs.getBoolean(K_AMOUNT_HIDDEN, false),
                copyStyle = prefs.getString(K_COPY, "playful") ?: "playful",
                updatedAt = prefs.getLong(K_UPDATED, 0L),
            ).sanitized()
        }

        fun save(context: Context, snapshot: WidgetSnapshot) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putInt(K_SCHEMA, snapshot.schema)
                .putString(K_MONTH, snapshot.monthKey)
                .putInt(K_STAGE, snapshot.stage)
                .putInt(K_RATIO, snapshot.ratioPermille)
                .putString(K_PERCENT, snapshot.percentText)
                .putString(K_WEIGHT, snapshot.weightText)
                .putString(K_TITLE, snapshot.titleText)
                .putString(K_PRIMARY, snapshot.primaryText)
                .putString(K_SECONDARY, snapshot.secondaryText)
                .putString(K_COMPACT_TAG, snapshot.compactTag)
                .putString(K_COMPACT_AMOUNT, snapshot.compactAmount)
                .putString(K_TONE, snapshot.colorTone)
                .putBoolean(K_AMOUNT_HIDDEN, snapshot.amountHidden)
                .putString(K_COPY, snapshot.copyStyle)
                .putLong(K_UPDATED, snapshot.updatedAt)
                .apply()
        }
    }
}
