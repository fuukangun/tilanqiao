import 'constants.dart';
import 'formatters.dart';

/// 宠物阶段。`slim`..`limit` 为活着的 5 档（序列化为 0–4），
/// `burst` 为撑爆（5），`unset` 表示未设置预算（序列化为 -1）。
///
/// 把 `unset` 放在枚举末尾，序列化时用 [petStageToIndex] 统一转换，
/// 避免「未设置」与「最瘦」共用 0 造成歧义。
enum PetStage { slim, soft, round, chubby, limit, burst, unset }

/// 阶段 → 快照里的整数。`unset` 固定为 -1。
int petStageToIndex(PetStage stage) =>
    stage == PetStage.unset ? -1 : stage.index;

/// 快照整数 → 阶段。越界一律夹取，不抛异常（外部写入或旧版本快照都可能越界）。
PetStage petStageFromIndex(int index) {
  if (index < 0) return PetStage.unset;
  if (index >= PetStage.burst.index) return PetStage.burst;
  return PetStage.values[index];
}

/// 由「预算 + 已用」推导阶段。纯函数，与 UI 无关。
///
/// - 预算为 null / <= 0 → [PetStage.unset]
/// - 已用 <= 0 → [PetStage.slim]（0% 单独成档）
/// - 比例 > 1.0 → [PetStage.burst]（超 1 分即爆）
/// - 其余按 [petStageThresholds] 左开右闭落档
PetStage resolvePetStage({int? budgetCents, required int usedCents}) {
  if (budgetCents == null || budgetCents <= 0) return PetStage.unset;
  if (usedCents <= 0) return PetStage.slim;
  final ratio = usedCents / budgetCents;
  if (ratio > 1.0) return PetStage.burst;
  for (var i = 0; i < petStageThresholds.length; i++) {
    if (ratio <= petStageThresholds[i]) {
      // thresholds[0] 对应 soft，依此类推。
      return PetStage.values[i + 1];
    }
  }
  return PetStage.limit;
}

/// 比例（0 ～ 1，超出按 1 夹取），未设置时返回 0。
double petProgress({int? budgetCents, required int usedCents}) {
  if (budgetCents == null || budgetCents <= 0) return 0;
  return (usedCents / budgetCents).clamp(0.0, 1.0);
}

/// 体重（克）：4.0kg ～ 8.5kg 线性映射，超过 100% 不再增重。
int petWeightGrams({int? budgetCents, required int usedCents}) {
  if (budgetCents == null || budgetCents <= 0) return petMinWeightGrams;
  final progress = (usedCents / budgetCents).clamp(0.0, 1.0);
  final span = petMaxWeightGrams - petMinWeightGrams;
  return petMinWeightGrams + (span * progress).round();
}

/// 体重文案，如 `5.7kg`。统一一位小数，等宽数字由原生负责。
///
/// 先在「克」上做十进制舍入到 0.1kg，再格式化——
/// 直接对 `grams / 1000` 调用 `toStringAsFixed(1)` 会踩浮点表示误差
/// （5755/1000 实际是 5.7549999…，会舍成 5.7 而不是 5.8）。
String petWeightText(int grams) {
  final tenths = (grams / 100).round();
  return '${(tenths / 10).toStringAsFixed(1)}kg';
}

/// 使用百分比，向下取整；超过 100% 时如实显示（如 `104%`）。
String petPercentText({int? budgetCents, required int usedCents}) {
  if (budgetCents == null || budgetCents <= 0) return '未设置';
  return '${(usedCents * 100 / budgetCents).floor()}%';
}

/// 颜色档：只由比例决定，与阶段解耦。
///
/// `blue` < 80% ≤ `amber` ≤ 100% < `red`，与 App 内预算卡三态完全一致。
String petColorTone(double ratio) {
  if (ratio > 1.0) return 'red';
  if (ratio >= budgetWarningRatio) return 'amber';
  return 'blue';
}

/// 副文案前缀：`< 80%` 用「还剩」，`80% ～ 100%` 用「只剩」。
///
/// 因此阶段 4（75%–100%）内部会有一次用词切换，与琥珀色的出现时机严格同步。
String petRemainLabel(double ratio) =>
    ratio < budgetWarningRatio ? '还剩' : '只剩';

/// 主文案。只由阶段决定；`gentle` 仅覆盖撑爆一行，其余复用。
String petTitle(PetStage stage, {bool gentle = false}) {
  switch (stage) {
    case PetStage.slim:
      return '粮仓满仓';
    case PetStage.soft:
      return '开胃小菜';
    case PetStage.round:
      return '有点圆润了';
    case PetStage.chubby:
      return '抱不动了';
    case PetStage.limit:
      return '最后一粒粮';
    case PetStage.burst:
      return gentle ? '橘座吃撑了' : '橘座撑爆了';
    case PetStage.unset:
      return '设个月度预算';
  }
}

/// 距月底的天数（不含今天）。31 日当天返回 0，文案显示「今天投胎」。
int petDaysLeft(DateTime now) {
  // DateTime(year, month + 1, 0) 得到本月最后一天。
  final lastDay = DateTime(now.year, now.month + 1, 0);
  final left = lastDay.day - now.day;
  return left < 0 ? 0 : left;
}

/// 撑爆时的天数文案。
String petDaysLeftText(int days) => days <= 0 ? '今天投胎' : '距投胎 $days 天';

/// 4×2 副文案。
///
/// - 常规档：`还剩 ¥1,842.00` / `只剩 ¥750.00`
/// - 撑爆档：`超支 ¥120.00 · 距投胎 28 天`（温和风格改为「下月再战」）
///
/// `amountHidden` 只替换**金额部分**，前缀词与「距投胎 N 天」保留——
/// 天数不是金额，藏起来反而让用户看不懂现在是什么状态。
String petSubCopy({
  required PetStage stage,
  required double ratio,
  required String amountText,
  int daysLeft = 0,
  bool gentle = false,
  bool amountHidden = false,
}) {
  final amount = amountHidden ? '¥•••' : amountText;
  if (stage == PetStage.burst) {
    final tail = gentle ? '下月再战' : petDaysLeftText(daysLeft);
    return '超支 $amount · $tail';
  }
  if (stage == PetStage.unset) return '点我开始投喂';
  return '${petRemainLabel(ratio)} $amount';
}

/// 2×2 金额行的前缀（弱化样式）。未设置时为空。
String petCompactTag({
  required PetStage stage,
  required double ratio,
}) {
  if (stage == PetStage.unset) return '';
  if (stage == PetStage.burst) return '超支';
  return petRemainLabel(ratio);
}

/// 2×2 金额行主体。**整数、不带小数位**（110dp 宽度下两位小数是噪声）。
///
/// - 未设置 → 引导语（待领养「点我设置」/ 跨月「点我投喂」）
/// - 隐私 → `¥•••`
/// - 撑爆 → 超支金额
/// - 其余 → 剩余金额
String petCompactAmount({
  required PetStage stage,
  required int? budgetCents,
  required int usedCents,
  bool amountHidden = false,
  String unsetHint = '点我设置',
}) {
  if (stage == PetStage.unset) return unsetHint;
  if (amountHidden) return '¥•••';
  final budget = budgetCents ?? 0;
  final cents = stage == PetStage.burst ? usedCents - budget : budget - usedCents;
  return '¥${formatCompactCents(cents < 0 ? 0 : cents)}';
}
