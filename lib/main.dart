import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/formatters.dart';
import 'data/app_repository.dart';
import 'data/database.dart';
import 'data/privacy_repository.dart';
import 'state/privacy_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDatabase.instance.init();

  // 冷启动物化：当月无记录且有默认预算时生成当月快照。
  // 放在 runApp 之前，首页首帧就能读到记录，不会先闪「未设置」。
  await AppRepository()
      .ensureMonthBudget(formatMonthKey(DateTime.now()));

  final privacyRepository = PrivacyRepository();
  final privacySnapshot = await privacyRepository.load();
  // 让原生镜像开关与数据库保持一致，避免数据被清理后仍残留 FLAG_SECURE。
  await privacyRepository.setEnabled(privacySnapshot.enabled);

  runApp(
    ProviderScope(
      overrides: [
        privacyRepositoryProvider.overrideWithValue(privacyRepository),
        privacyInitialSnapshotProvider.overrideWithValue(privacySnapshot),
      ],
      child: const TilanqiaoApp(),
    ),
  );
}
