import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/database.dart';
import 'data/privacy_repository.dart';
import 'state/privacy_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDatabase.instance.init();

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
