import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/widget_bridge.dart';
import 'app_providers.dart';

/// 桌面上的小组件实例数。
///
/// `autoDispose`：这个值只有在用户进出设置页 / 首页时才需要准确，
/// 没必要常驻内存。用户去桌面加了一个再回来，重新查询就是最新值。
final widgetInstanceCountProvider = FutureProvider.autoDispose<int>((ref) async {
  return const WidgetBridge().count();
});

/// 首页一次性引导条是否已被关掉。
final widgetHintDismissedProvider = FutureProvider<bool>((ref) async {
  return ref.watch(repositoryProvider).widgetHintDismissed();
});

/// 桌面小组件是否展示金额。默认 `true`。
///
/// **与隐私模式无关**：隐私模式管的是 App 内要不要解锁，桌面露不露金额
/// 是另一个诉求，由「设置 → 桌面」里的开关单独控制。
///
/// 内存里的值只是 UI 镜像，权威来源永远是数据库——`WidgetSync` 推快照时
/// 直接读库，避免冷启动时这里还没加载完就把「隐藏」误判成「显示」。
final widgetShowAmountProvider = StateProvider<bool>((ref) => true);

/// 启动时把数据库里的开关读进 [widgetShowAmountProvider]。
///
/// 与 `themeBootstrapProvider` 同一套模式：StateProvider 提供同步读取，
/// FutureProvider 负责一次性对齐磁盘状态。
final widgetSettingsBootstrapProvider = FutureProvider<void>((ref) async {
  final show = await ref.read(repositoryProvider).widgetShowAmount();
  ref.read(widgetShowAmountProvider.notifier).state = show;
});
