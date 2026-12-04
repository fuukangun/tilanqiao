import 'package:flutter/material.dart';

import '../../data/widget_snapshot.dart';

/// 小组件卡片色板。
///
/// 与 `android/app/src/main/res/values/colors.xml` 一一对应。**故意不复用
/// [AppPalette]**：桌面卡片用的是暖白底 + 独立墨色，与 App 内的冷白底不是一套，
/// 复用会让预览页看起来「像 App 里的卡片」而不是「像桌面上的卡片」。
class _WidgetColors {
  final bool dark;

  const _WidgetColors(this.dark);

  Color get bg => dark ? const Color(0xFF1C2129) : const Color(0xFFFFFBF4);
  Color get line => dark ? const Color(0xFF2A323D) : const Color(0xFFF1E6D6);
  Color get ink => dark ? const Color(0xFFDCE3EC) : const Color(0xFF2F3947);
  Color get strong => dark ? const Color(0xFFE9EDF4) : const Color(0xFF18212F);
  Color get muted => dark ? const Color(0xFF7E8A9B) : const Color(0xFFA3ACB9);
  Color get track => dark ? const Color(0xFF2C3542) : const Color(0xFFEFE5D5);
  Color get brand => dark ? const Color(0xFF7C9BFF) : const Color(0xFF3B6EF6);
  Color get amber => dark ? const Color(0xFFE0A23C) : const Color(0xFFBA7517);
  Color get exp => dark ? const Color(0xFFF26564) : const Color(0xFFE24B4A);

  /// 颜色档 → 强调色。与 `PetPalette.accentColor` 同口径。
  Color accent(String tone) => switch (tone) {
        'amber' => amber,
        'red' => exp,
        _ => brand,
      };

  /// 2×2 金额取色：未设置 muted、撑爆红、其余墨色。
  Color amount(int stage) {
    if (stage < 0) return muted;
    if (stage >= 5) return exp;
    return ink;
  }
}

/// 桌面小组件的 **App 内 1:1 复刻**。
///
/// 入参直接用 [WidgetSnapshot]——预览页与桌面吃同一份数据，
/// 这样「预览里是这样，桌面却是那样」这类漂移在结构上就不可能发生。
///
/// 设计尺寸固定为 2×2 的 176×176 与 4×2 的 400×176（与视觉稿一致），
/// 实际显示大小交给外层 [FittedBox] 缩放。
class PetWidgetCard extends StatelessWidget {
  final WidgetSnapshot snapshot;
  final bool wide;
  final bool dark;

  const PetWidgetCard({
    super.key,
    required this.snapshot,
    this.wide = true,
    this.dark = false,
  });

  static const double compactSize = 176;
  static const double wideWidth = 400;
  static const double wideHeight = 176;

  /// 设计尺寸的宽高比，外层做 AspectRatio 用。
  static double aspectRatio(bool wide) =>
      wide ? wideWidth / wideHeight : 1.0;

  /// 猫图资源。与 `PetPalette.drawableFor` 的映射保持一致：**只看阶段**。
  ///
  /// 金额是否隐藏不影响猫的形象——蒙眼猫那套已经废弃，
  /// 它会把 5 档体型差异抹平成同一张图，而体型正是小组件最该传达的信号。
  String get _asset {
    final stage = snapshot.stage;
    if (stage < 0) return 'assets/pet/pet_unset.png';
    return 'assets/pet/pet_stage_${stage.clamp(0, 5)}.png';
  }

  /// 金额被藏起来时，紧贴金额放一枚小锁。
  ///
  /// 语义是「这个数字被藏了」，不是「整张卡是隐私态」——
  /// 所以它跟着金额走，而不是贴在卡片右上角。
  bool get _showLock => snapshot.amountHidden && snapshot.stage >= 0;

  @override
  Widget build(BuildContext context) {
    final colors = _WidgetColors(dark);
    final size = wide
        ? const Size(wideWidth, wideHeight)
        : const Size(compactSize, compactSize);

    return SizedBox(
      width: size.width,
      height: size.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.line),
        ),
        child: wide ? _buildWide(colors) : _buildCompact(colors),
      ),
    );
  }

  /// 2×2：猫 + 百分比(主) + 体重(次) + 金额行。
  Widget _buildCompact(_WidgetColors colors) {
    final unset = snapshot.stage < 0;
    final accent = unset ? colors.muted : colors.accent(snapshot.colorTone);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        children: [
          Expanded(
            child: Image.asset(_asset, fit: BoxFit.contain),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                snapshot.percentText,
                style: TextStyle(
                  fontSize: 19,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (!unset && snapshot.weightText.isNotEmpty) ...[
                const SizedBox(width: 5),
                Text(
                  '· ${snapshot.weightText}',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    color: colors.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              if (!unset && snapshot.compactTag.isNotEmpty) ...[
                Text(
                  snapshot.compactTag,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(width: 3),
              ],
              Text(
                snapshot.compactAmount,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.1,
                  fontWeight: unset ? FontWeight.w600 : FontWeight.w700,
                  letterSpacing: -0.1,
                  color: colors.amount(snapshot.stage),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (_showLock) ...[
                const SizedBox(width: 4),
                Icon(Icons.lock_rounded, size: 11, color: colors.muted),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// 4×2：标题 + 体重(主) + 已用百分比(次) + 进度条 + 主文案 + 副文案。
  Widget _buildWide(_WidgetColors colors) {
    final unset = snapshot.stage < 0;
    final accent = unset ? colors.muted : colors.accent(snapshot.colorTone);
    final progress = (snapshot.ratioPermille / 1000).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Image.asset(_asset, width: 104, height: 104, fit: BoxFit.contain),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  snapshot.titleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      unset
                          ? snapshot.percentText
                          : (snapshot.weightText.isEmpty
                              ? snapshot.percentText
                              : snapshot.weightText),
                      style: TextStyle(
                        fontSize: 25,
                        height: 1.05,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (!unset) ...[
                      const SizedBox(width: 7),
                      Text(
                        '已用 ${snapshot.percentText}',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: colors.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 6,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ColoredBox(color: colors.track),
                        ),
                        FractionallySizedBox(
                          widthFactor: progress,
                          child: ColoredBox(color: accent),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  snapshot.primaryText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (_showLock) ...[
                      Icon(Icons.lock_rounded, size: 11, color: colors.muted),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        snapshot.secondaryText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 把 [PetWidgetCard] 按可用宽度等比缩放到屏幕里。
class ScaledPetWidgetCard extends StatelessWidget {
  final WidgetSnapshot snapshot;
  final bool wide;
  final bool dark;

  /// 相对设计尺寸的额外缩放，1.0 表示铺满可用宽度。
  final double factor;

  const ScaledPetWidgetCard({
    super.key,
    required this.snapshot,
    this.wide = true,
    this.dark = false,
    this.factor = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: PetWidgetCard.aspectRatio(wide) / factor,
      child: FittedBox(
        fit: BoxFit.contain,
        child: PetWidgetCard(snapshot: snapshot, wide: wide, dark: dark),
      ),
    );
  }
}
