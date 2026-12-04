import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/pet_widget.dart';
import 'models.dart';

/// 推送给桌面小组件的完整快照。
///
/// **所有文案都在这里生成**，原生只做 `setText`——金额格式化（千分位、
/// 两位小数 vs 整数）在 Dart 已有 [formatCents]，原生重写一遍必然产生
/// 「App 显示 ¥1,842.00、桌面显示 ¥1842.0」这类不一致。
///
/// 字段与 `WidgetSnapshot.kt` 一一对应，键名用 camelCase。
class WidgetSnapshot {
  /// 快照 schema 版本，不匹配时原生视为无快照并渲染骨架。
  final int schema;

  /// 快照对应的月份，`yyyy-MM`。与当前月份不一致时原生走跨月降级。
  final String monthKey;

  /// 阶段整数：`-1` 未设置，`0..4` 常规档，`5` 撑爆。
  final int stage;

  /// 比例千分数，用于进度条宽度。超过 1000 时按 1000 渲染。
  final int ratioPermille;

  final String percentText;
  final String weightText;
  final String titleText;
  final String primaryText;
  final String secondaryText;

  /// 2×2 金额行的弱化前缀：`还剩` / `只剩` / `超支` / 空。
  final String compactTag;

  /// 2×2 金额行主体：`¥1,830` / `¥•••` / `点我设置`。
  final String compactAmount;

  /// 颜色档：`blue` / `amber` / `red`。只由比例决定，与阶段解耦。
  final String colorTone;

  /// 是否隐藏金额。为 `true` 时金额显示为 `¥•••`，百分比与体重照常。
  ///
  /// 由「设置 → 桌面 → 小组件显示金额」决定，**与隐私模式无关**。
  final bool amountHidden;

  /// 文案风格：`playful` / `gentle`。
  final String copyStyle;

  final int updatedAt;

  const WidgetSnapshot({
    required this.schema,
    required this.monthKey,
    required this.stage,
    required this.ratioPermille,
    required this.percentText,
    required this.weightText,
    required this.titleText,
    required this.primaryText,
    required this.secondaryText,
    required this.compactTag,
    required this.compactAmount,
    required this.colorTone,
    required this.amountHidden,
    required this.copyStyle,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'schema': schema,
        'monthKey': monthKey,
        'stage': stage,
        'ratioPermille': ratioPermille,
        'percentText': percentText,
        'weightText': weightText,
        'titleText': titleText,
        'primaryText': primaryText,
        'secondaryText': secondaryText,
        'compactTag': compactTag,
        'compactAmount': compactAmount,
        'colorTone': colorTone,
        'amountHidden': amountHidden,
        'copyStyle': copyStyle,
        'updatedAt': updatedAt,
      };

  /// 用于「内容未变则跳过推送」的比对。
  ///
  /// 不比较 [updatedAt]，否则每次推送都会因时间戳不同而判定为「有变化」。
  String get contentSignature => [
        schema,
        monthKey,
        stage,
        ratioPermille,
        percentText,
        weightText,
        titleText,
        primaryText,
        secondaryText,
        compactTag,
        compactAmount,
        colorTone,
        amountHidden,
        copyStyle,
      ].join('|');
}

/// 由「预算记录 + 当月支出 + 金额显示开关」构造快照。
///
/// 纯计算，不做 IO，便于单测。
WidgetSnapshot buildWidgetSnapshot({
  required String monthKey,
  required MonthBudget? budget,
  required int expenseCents,
  required bool amountHidden,
  bool gentle = false,
  DateTime? now,
}) {
  final budgetCents = budget?.effectiveCents;
  final stage = resolvePetStage(
    budgetCents: budgetCents,
    usedCents: expenseCents,
  );
  final ratio = budgetCents == null
      ? 0.0
      : (expenseCents / budgetCents);
  final month = int.tryParse(monthKey.substring(5, 7)) ?? 1;
  final daysLeft = petDaysLeft(now ?? DateTime.now());

  final isUnset = stage == PetStage.unset;
  final isBurst = stage == PetStage.burst;

  // 4×2 副文案的金额：常规档是「剩余」，撑爆是「超支」，都用两位小数。
  final int subCents;
  if (isBurst) {
    subCents = expenseCents - (budgetCents ?? 0);
  } else {
    subCents = (budgetCents ?? 0) - expenseCents;
  }
  final amountText = '¥${formatCents(subCents < 0 ? 0 : subCents)}';

  return WidgetSnapshot(
    schema: widgetSchemaVersion,
    monthKey: monthKey,
    stage: petStageToIndex(stage),
    ratioPermille: (ratio.clamp(0.0, 1.0) * 1000).round(),
    percentText: petPercentText(
      budgetCents: budgetCents,
      usedCents: expenseCents,
    ),
    weightText: isUnset
        ? ''
        : petWeightText(petWeightGrams(
            budgetCents: budgetCents,
            usedCents: expenseCents,
          )),
    titleText: isUnset ? '本月口粮' : '$month月口粮',
    primaryText: petTitle(stage, gentle: gentle),
    secondaryText: petSubCopy(
      stage: stage,
      ratio: ratio,
      amountText: amountText,
      daysLeft: daysLeft,
      gentle: gentle,
      amountHidden: amountHidden,
    ),
    compactTag: petCompactTag(stage: stage, ratio: ratio),
    compactAmount: petCompactAmount(
      stage: stage,
      budgetCents: budgetCents,
      usedCents: expenseCents,
      amountHidden: amountHidden,
    ),
    colorTone: petColorTone(ratio),
    amountHidden: amountHidden,
    copyStyle: gentle ? 'gentle' : 'playful',
    updatedAt: DateTime.now().millisecondsSinceEpoch,
  );
}

// 跨月降级态没有对应的 Dart 构造函数：它只在「原生发现快照月份 ≠ 当前月份」时出现，
// 由 `PetRenderer.resolveSnapshot` 就地改写快照字段生成（见技术方案 §4.4）。
// 这里不提供 `buildStaleWidgetSnapshot`，避免出现「Dart 也造一份、原生也造一份」的两套降级逻辑。
