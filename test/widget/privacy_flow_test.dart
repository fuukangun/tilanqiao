import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tilanqiao/data/database.dart';
import 'package:tilanqiao/data/models.dart';
import 'package:tilanqiao/data/privacy_channel.dart';
import 'package:tilanqiao/data/privacy_repository.dart';
import 'package:tilanqiao/router/app_router.dart';
import 'package:tilanqiao/state/app_providers.dart';
import 'package:tilanqiao/state/privacy_providers.dart';
import 'package:tilanqiao/theme/app_theme.dart';
import 'package:tilanqiao/ui/widgets/pin_input.dart';

/// 绕开 sqflite 与 PBKDF2：只记录状态，让路由与界面逻辑可被单独验证。
class _FakePrivacyRepository extends PrivacyRepository {
  _FakePrivacyRepository({this.enabled = false, this.pin});

  bool enabled;
  String? pin;
  int graceSeconds = 30;
  String unlockMethod = 'pin';
  int hideCoverCalls = 0;

  PrivacySnapshot get snapshot => PrivacySnapshot(
        enabled: enabled,
        hasPin: pin != null,
        graceSeconds: graceSeconds,
        unlockMethod: unlockMethod,
      );

  @override
  Future<PrivacySnapshot> load() async => snapshot;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<void> setEnabled(bool value) async => enabled = value;

  @override
  Future<bool> hasPin() async => pin != null;

  @override
  Future<void> setPin(String value) async => pin = value;

  @override
  Future<bool> verifyPin(String value) async => value == pin;

  @override
  Future<int> getGraceSeconds() async => graceSeconds;

  @override
  Future<void> setGraceSeconds(int seconds) async => graceSeconds = seconds;

  @override
  Future<String> getUnlockMethod() async => unlockMethod;

  @override
  Future<void> setUnlockMethod(String method) async => unlockMethod = method;

  @override
  Future<void> hideCover() async => hideCoverCalls++;

  @override
  Future<bool> canAuthenticate() async => false;

  @override
  Future<BiometricResult> authenticate(String purpose) async =>
      BiometricResult.canceled;
}

class _Harness {
  _Harness({_FakePrivacyRepository? repository})
      : repository = repository ?? _FakePrivacyRepository() {
    container = ProviderContainer(
      overrides: [
        privacyRepositoryProvider.overrideWithValue(this.repository),
        privacyInitialSnapshotProvider
            .overrideWithValue(this.repository.snapshot),
        categoriesProvider.overrideWith((ref) async => <CategoryRecord>[]),
        // 单例 notifier 不随容器销毁，否则第二个用例会拿到已 dispose 的实例。
        dbChangesProvider.overrideWith((ref) => DbChangeNotifier()),
      ],
    );
    router = container.read(routerProvider);
  }

  final _FakePrivacyRepository repository;
  late final ProviderContainer container;
  late final GoRouter router;

  Widget get app => UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      );

  void dispose() => container.dispose();

  /// 冷启动快照一律是锁定态，这里模拟「用户已解锁并停在设置页」。
  Future<void> unlock() async {
    final pin = repository.pin;
    if (!repository.enabled || pin == null) return;
    await container.read(privacyControllerProvider.notifier).verifyPin(pin);
  }
}

Future<void> _pumpApp(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(harness.app);
  harness.router.go('/settings');
  await tester.pumpAndSettle();
}

Future<void> _enterPin(WidgetTester tester, String pin) async {
  for (final digit in pin.split('')) {
    await tester.tap(
      find.descendant(of: find.byType(PinKeypad), matching: find.text(digit)),
    );
    await tester.pump();
  }
  await tester.pump();
}

/// 等待异步保存完成、路由跳转落地。
Future<void> _settleRoute(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1170, 2532);
    view.devicePixelRatio = 3;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('首次开启隐私模式：设置完密码回到设置页', (tester) async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await _pumpApp(tester, harness);

    await tester.tap(find.text('隐私模式'));
    await tester.pumpAndSettle();
    expect(find.byType(PinKeypad), findsOneWidget, reason: '应进入设置密码页');

    await _enterPin(tester, '135790');
    expect(find.text('再输入一次'), findsOneWidget);
    await _enterPin(tester, '135790');
    await _settleRoute(tester);

    expect(harness.repository.enabled, isTrue);
    expect(harness.repository.pin, '135790');
    expect(find.byType(PinKeypad), findsNothing, reason: '保存后应离开密码页');
    expect(find.text('隐私模式'), findsOneWidget, reason: '应回到设置页');
  });

  testWidgets('弱密码在第一次输入就被拦截，不必等确认步', (tester) async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await _pumpApp(tester, harness);

    await tester.tap(find.text('隐私模式'));
    await tester.pumpAndSettle();
    expect(find.text('输入 6 位密码'), findsOneWidget);

    await _enterPin(tester, '111111');
    expect(find.text('请勿使用 6 位相同数字'), findsOneWidget);
    expect(find.text('再输入一次'), findsNothing, reason: '弱密码不应进入确认步');
    expect(find.text('输入 6 位密码'), findsOneWidget);
    expect(harness.repository.enabled, isFalse);
    expect(harness.repository.pin, isNull);

    // 拦截后继续输入合法密码，仍可正常走完两步。
    await _enterPin(tester, '135790');
    expect(find.text('再输入一次'), findsOneWidget);
    await _enterPin(tester, '135790');
    await _settleRoute(tester);
    expect(harness.repository.pin, '135790');
  });

  testWidgets('修改密码：设置完新密码回到设置页', (tester) async {
    final harness = _Harness(
      repository: _FakePrivacyRepository(enabled: true, pin: '135790'),
    );
    addTearDown(harness.dispose);
    await harness.unlock();
    await _pumpApp(tester, harness);

    harness.router.push('/privacy/pin?mode=change');
    await tester.pumpAndSettle();
    expect(find.byType(PinKeypad), findsOneWidget);

    await _enterPin(tester, '246802');
    await _enterPin(tester, '246802');
    await _settleRoute(tester);

    expect(harness.repository.pin, '246802');
    expect(find.byType(PinKeypad), findsNothing, reason: '保存后应离开密码页');
    expect(find.text('隐私模式'), findsOneWidget, reason: '应回到设置页');
  });

  testWidgets('解锁方式默认密码优先，设置项展示当前值', (tester) async {
    final harness = _Harness(
      repository: _FakePrivacyRepository(enabled: true, pin: '135790'),
    );
    addTearDown(harness.dispose);
    await harness.unlock();
    await _pumpApp(tester, harness);

    expect(find.text('解锁方式'), findsOneWidget);
    expect(find.text('密码优先'), findsOneWidget);
  });

  testWidgets('无指纹设备上不能切到指纹优先', (tester) async {
    final harness = _Harness(
      repository: _FakePrivacyRepository(enabled: true, pin: '135790'),
    );
    addTearDown(harness.dispose);
    await harness.unlock();
    await _pumpApp(tester, harness);

    await tester.tap(find.text('解锁方式'));
    await tester.pumpAndSettle();
    expect(find.text('密码优先'), findsWidgets);
    expect(find.text('指纹优先'), findsOneWidget);

    await tester.tap(find.text('指纹优先'));
    await tester.pumpAndSettle();

    expect(harness.repository.unlockMethod, 'pin');
    // 禁用行不响应，弹层仍在；点遮罩关掉后条目应保持「密码优先」。
    await tester.tapAt(const Offset(195, 60));
    await tester.pumpAndSettle();
    expect(find.text('密码优先'), findsOneWidget);
  });
}
