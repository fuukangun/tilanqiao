import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../data/widget_bridge.dart';
import '../data/widget_snapshot.dart';
import 'app_providers.dart';
import 'widget_providers.dart';

/// 桌面小组件的快照推送调度。
///
/// 设计要点：
/// - **只在 Dart 侧计算**，原生只做 `setText` 与 `setImageViewResource`；
/// - 300ms 防抖，连续快速记账只推最后一次；
/// - 内容签名相同则跳过推送，减少 Launcher 重绘；
/// - 任何异常静默，绝不影响记账主流程。
class WidgetSync {
  WidgetSync(this._ref);

  final Ref _ref;
  static const WidgetBridge _bridge = WidgetBridge();
  static const Duration _debounceDuration = Duration(milliseconds: 300);

  Timer? _debounce;
  String? _lastSignature;
  bool _pushing = false;

  /// 安排一次推送。`immediate` 用于跨月、隐私开关这类「必须马上生效」的变更。
  void schedule({bool immediate = false}) {
    _debounce?.cancel();
    if (immediate) {
      unawaited(_push());
      return;
    }
    _debounce = Timer(_debounceDuration, () => unawaited(_push()));
  }

  /// 冷启动时直接推一次，让桌面首帧就是最新数据。
  Future<void> pushNow() => _push();

  Future<void> _push() async {
    // 上一次还没推完就跳过；下一次变更会重新触发。
    if (_pushing) return;
    _pushing = true;
    try {
      final snapshot = await _buildSnapshot();
      if (snapshot.contentSignature == _lastSignature) return;
      await _bridge.push(snapshot);
      // 无论是否有小组件实例都记录签名：没有实例时也避免每次记账重复构建。
      _lastSignature = snapshot.contentSignature;
    } catch (_) {
      // 桌面异常不能影响记账，静默丢弃。
    } finally {
      _pushing = false;
    }
  }

  Future<WidgetSnapshot> _buildSnapshot() async {
    final repository = _ref.read(repositoryProvider);
    final monthKey = formatMonthKey(DateTime.now());

    final budget = await repository.monthBudget(monthKey);
    final transactions = await repository.transactions();
    final expenseCents = transactions
        .where((item) =>
            item.type == typeExpense &&
            monthKeyFromIso(item.occurredAt) == monthKey)
        .fold(0, (sum, item) => sum + item.amountCents);

    // 权威来源是数据库，不是内存里的 StateProvider ——
    // 冷启动时 StateProvider 可能还没加载完，读它会把「隐藏」误判成「显示」。
    final showAmount = await repository.widgetShowAmount();

    return buildWidgetSnapshot(
      monthKey: monthKey,
      budget: budget,
      expenseCents: expenseCents,
      amountHidden: !showAmount,
    );
  }

  void dispose() {
    _debounce?.cancel();
    _debounce = null;
  }
}

/// 挂载点：`app.dart` 里 `ref.watch(widgetSyncProvider)` 一次即可。
///
/// 三个监听源：
/// - `dbChangesProvider`：流水、预算、分类等一切写操作，走 300ms 防抖；
/// - `widgetShowAmountProvider`：用户切换「小组件显示金额」，立即生效；
/// - `currentMonthKeyProvider`：跨月，立即生效。
///
/// **不再监听隐私模式**：桌面金额由「桌面」分组里的独立开关控制，
/// 与 App 内要不要解锁是两件事。
final widgetSyncProvider = Provider<WidgetSync>((ref) {
  final sync = WidgetSync(ref);

  ref.listen(dbChangesProvider, (_, __) => sync.schedule());

  ref.listen<bool>(widgetShowAmountProvider, (previous, next) {
    if (previous != next) sync.schedule(immediate: true);
  });

  ref.listen<String>(currentMonthKeyProvider, (previous, next) {
    if (previous != next) sync.schedule(immediate: true);
  });

  // 冷启动推一次。
  unawaited(sync.pushNow());

  ref.onDispose(sync.dispose);
  return sync;
});
