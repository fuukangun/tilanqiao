import 'package:flutter/material.dart';

const String appName = '提篮桥';
const String appVersion = '1.6.0';

/// 发布版本日期，展示在「关于」页版本号后面。
/// 每次出包改版本号时同步改这里。
const String releaseDate = '2026-12-04';
const String backupFormat = 'tilanqiao-backup';
const int backupSchemaVersion = 1;
const String currencyCode = 'CNY';

/// 隐私模式：原生通道与本地存储键。
const String privacyChannelName = 'com.tilanqiao.tilanqiao/privacy';
const String privacyEnabledKey = 'privacy_mode_enabled';
const String privacyGraceKey = 'privacy_grace_seconds';
const String privacyPinSaltKey = 'privacy_pin_salt';
const String privacyPinHashKey = 'privacy_pin_hash';
const String privacyPinIterationsKey = 'privacy_pin_iterations';
const String privacyUnlockMethodKey = 'privacy_unlock_method';

/// 宽限期允许的取值（秒）：立即 / 30 秒 / 1 分钟 / 3 分钟 / 5 分钟。
const List<int> privacyGraceOptions = [0, 30, 60, 180, 300];
const int privacyDefaultGraceSeconds = 30;
const int privacyMaxGraceSeconds = 300;

/// 解锁方式：pin 密码优先，biometric 指纹优先（进入解锁页即唤起系统指纹）。
const String unlockMethodPin = 'pin';
const String unlockMethodBiometric = 'biometric';
const List<String> privacyUnlockMethods = [
  unlockMethodPin,
  unlockMethodBiometric
];
const String privacyDefaultUnlockMethod = unlockMethodPin;

const Color brandColor = Color(0xFF3B6EF6);
const Color expenseColor = Color(0xFFE24B4A);
const Color incomeColor = Color(0xFF12A150);
const Color mutedColor = Color(0xFF8792A2);
const Color lineColor = Color(0xFFE8ECF2);
const Color surfaceColor = Color(0xFFF7F9FC);

const String typeExpense = 'expense';
const String typeIncome = 'income';

// ---------------------------------------------------------------------------
// 月度预算（v1.5.0）
// ---------------------------------------------------------------------------

/// 默认每月预算在 `app_meta` 中的键，值为整数分的十进制字符串。
const String defaultBudgetMetaKey = 'default_budget_cents';

/// 预算金额范围：¥0.01 ～ ¥9,999,999.99。
const int budgetMinCents = 1;
const int budgetMaxCents = 999999999;

/// 弹层里的快捷金额：¥1,000 / ¥2,000 / ¥3,000 / ¥5,000。
const List<int> budgetQuickCents = [100000, 200000, 300000, 500000];

/// 接近上限的阈值：达到 80% 转琥珀色。
const double budgetWarningRatio = 0.8;

/// 月份键格式，定长 `yyyy-MM`，字典序与时间序一致。
final RegExp budgetMonthKeyPattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');

/// 月记录的三种来源。
/// - `default`：冷启动/回前台时按默认预算物化
/// - `manual`：用户在首页手动设置
/// - `cleared`：用户明确「本月不设」，用于阻止默认值再次生成
const String budgetSourceDefault = 'default';
const String budgetSourceManual = 'manual';
const String budgetSourceCleared = 'cleared';

/// 趋势窗口长度（含右端）。
const int trendWindowMonths = 12;

// ---------------------------------------------------------------------------
// 桌面小组件「橘座粮仓」（v1.6.0）
// ---------------------------------------------------------------------------

/// 宠物阶段阈值，左开右闭，步长 25%，共 5 档（0 单独成档）。
///
/// 与 [budgetWarningRatio]（80%）**解耦**：档位只管体型；
/// 颜色与「还剩/只剩」的用词按 80% 切换，与 App 内预算卡三态口径一致。
const List<double> petStageThresholds = [0.25, 0.50, 0.75, 1.00];

/// 小组件的原生通道名与快照存储文件名。
const String widgetChannelName = 'com.tilanqiao.tilanqiao/widget';
const String widgetPrefsName = 'pet_widget_prefs';

/// 快照 schema 版本。原生读到的版本不匹配时视为无快照，渲染骨架。
///
/// v2：`privacyHidden` 改名为 `amountHidden` —— 金额是否隐藏不再由隐私模式驱动，
/// 而是「桌面」分组里的独立开关。字段语义变了，必须升版本让旧快照失效，
/// 否则原生会把「隐私态隐藏」误读成「用户要求显示」。
const int widgetSchemaVersion = 2;

/// 体重映射区间：4.0kg ～ 8.5kg。
const int petMinWeightGrams = 4000;
const int petMaxWeightGrams = 8500;

/// 2×2 与 4×2 的判定阈值：实测可用宽度 < 180dp 走紧凑布局。
const double widgetCompactMaxWidthDp = 180;

/// 当月首次撑爆提示的去重键，值为 `yyyy-MM`。
const String petBurstNotifiedMonthKey = 'pet_burst_notified_month';

/// 首页「把橘座放到桌面」引导条的关闭键。
const String petWidgetHintDismissedKey = 'pet_widget_hint_dismissed';

/// 桌面小组件是否展示金额，`'1'` 展示 / `'0'` 隐藏。缺省视为展示。
///
/// **与隐私模式完全解耦**：隐私模式管的是 App 内要不要解锁，
/// 桌面露不露金额是另一回事，由用户在「桌面」分组单独决定。
const String widgetShowAmountKey = 'widget_show_amount';

// ---------------------------------------------------------------------------
// 底部导航与提示避让（FR-26）
// ---------------------------------------------------------------------------

/// 底部导航可视高度，`_BottomBar` 的 SizedBox 与 `BottomBarInset` 共用此值。
const double bottomBarHeight = 62;

/// 提示与底部导航之间的间隙。
const double snackGapAboveBar = 12;

/// 无底部导航页面的贴底间距。
const double snackGapDefault = 16;

// ---------------------------------------------------------------------------
// 分类选择器（FR-27）
// ---------------------------------------------------------------------------

const int categoryGridColumns = 4;
const int categoryGridMaxRows = 2;

/// 备注最大长度。
/// 备注会拼进明细列表的标题行（「餐饮 · 备注」），太长会把分类名和时间挤掉，
/// 所以按一行能完整显示的字数卡在 12 个字。
const int noteMaxLength = 12;

/// 预设分类，与视觉稿 P02 的记一笔分类网格一致。
/// 支出 8 个（「酒店」在「其他」之前，「其他」固定末位）；收入 7 个。
/// 注：PRD 第 4 章原列 11 个支出分类（多出教育 / 人情 / 旅行），
/// 按「以视觉稿为准」的约定收敛为 8 个。
const List<Map<String, dynamic>> presetCategories = [
  {
    'id': 'exp_food',
    'name': '餐饮',
    'type': typeExpense,
    'icon': 'restaurant',
    'color': '#E24B4A',
    'sortOrder': 1
  },
  {
    'id': 'exp_transport',
    'name': '交通',
    'type': typeExpense,
    'icon': 'car',
    'color': '#378ADD',
    'sortOrder': 2
  },
  {
    'id': 'exp_shopping',
    'name': '购物',
    'type': typeExpense,
    'icon': 'bag',
    'color': '#7F77DD',
    'sortOrder': 3
  },
  {
    'id': 'exp_housing',
    'name': '居住',
    'type': typeExpense,
    'icon': 'home',
    'color': '#12A150',
    'sortOrder': 4
  },
  {
    'id': 'exp_fun',
    'name': '娱乐',
    'type': typeExpense,
    'icon': 'play',
    'color': '#D4537E',
    'sortOrder': 5
  },
  {
    'id': 'exp_medical',
    'name': '医疗',
    'type': typeExpense,
    'icon': 'cross',
    'color': '#E24B4A',
    'sortOrder': 6
  },
  {
    'id': 'exp_hotel',
    'name': '酒店',
    'type': typeExpense,
    'icon': 'bed',
    'color': '#D4537E',
    'sortOrder': 7
  },
  {
    'id': 'exp_other',
    'name': '其他',
    'type': typeExpense,
    'icon': 'dots',
    'color': '#888780',
    'sortOrder': 8
  },
  {
    'id': 'inc_salary',
    'name': '工资',
    'type': typeIncome,
    'icon': 'case',
    'color': '#0F6E56',
    'sortOrder': 1
  },
  {
    'id': 'inc_bonus',
    'name': '奖金',
    'type': typeIncome,
    'icon': 'star',
    'color': '#BA7517',
    'sortOrder': 2
  },
  {
    'id': 'inc_parttime',
    'name': '兼职',
    'type': typeIncome,
    'icon': 'case',
    'color': '#378ADD',
    'sortOrder': 3
  },
  {
    'id': 'inc_invest',
    'name': '理财',
    'type': typeIncome,
    'icon': 'trend',
    'color': '#12A150',
    'sortOrder': 4
  },
  {
    'id': 'inc_redpacket',
    'name': '红包',
    'type': typeIncome,
    'icon': 'gift',
    'color': '#E24B4A',
    'sortOrder': 5
  },
  {
    'id': 'inc_reimburse',
    'name': '报销',
    'type': typeIncome,
    'icon': 'receipt',
    'color': '#7F77DD',
    'sortOrder': 6
  },
  {
    'id': 'inc_other',
    'name': '其他',
    'type': typeIncome,
    'icon': 'dots',
    'color': '#888780',
    'sortOrder': 7
  },
];

/// 已下线的预设分类：升级时若未被流水引用则软删除。
const List<String> retiredPresetCategoryIds = [
  'exp_edu',
  'exp_gift',
  'exp_travel',
];

IconData iconByName(String name) {
  switch (name) {
    case 'restaurant':
      return Icons.restaurant;
    case 'car':
      return Icons.directions_car_outlined;
    case 'bag':
      return Icons.shopping_bag_outlined;
    case 'home':
      return Icons.home_outlined;
    case 'play':
      return Icons.play_circle_outline;
    case 'cross':
      return Icons.medical_services_outlined;
    case 'book':
      return Icons.menu_book_outlined;
    case 'gift':
      return Icons.card_giftcard_outlined;
    case 'plane':
      return Icons.flight_outlined;
    case 'bed':
      return Icons.hotel_outlined;
    case 'case':
      return Icons.work_outline;
    case 'star':
      return Icons.star_outline;
    case 'trend':
      return Icons.trending_up;
    case 'receipt':
      return Icons.receipt_long_outlined;
    case 'shield':
      return Icons.shield_outlined;
    case 'phone':
      return Icons.smartphone;
    // 红包 / 咖啡豆 / 返现三枚见 FR-41。
    // 注意：红包与咖啡豆在界面上**不走这里**——Material 没有对应图形，
    // 实际由 CategoryIcon 自绘（lib/ui/widgets/category_icon.dart）。
    // 下面两条只是兜底映射，供任何直接用 IconData 的路径使用；
    // 别拿 redeem / card_giftcard 顶红包，那两个是「盒子 + 蝴蝶结」，
    // 和上面的 gift 缩到 24dp 后几乎分不出来。
    case 'redpacket':
      return Icons.markunread;
    case 'coffee':
      return Icons.coffee;
    // 返现：双向箭头 + 货币符号，语义是「钱回来了」。
    case 'cashback':
      return Icons.currency_exchange;
    default:
      return Icons.more_horiz;
  }
}

Color colorByHex(String hex, Color fallback) {
  final value = int.tryParse(hex.replaceAll('#', ''), radix: 16);
  if (value == null) return fallback;
  return Color(value | 0xFF000000);
}
