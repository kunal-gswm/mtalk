import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_config.dart';
import 'core/config/app_router.dart';
import 'core/theme/app_theme.dart';
import 'shared/components/animated_splash_screen.dart';

class MoneyTalksApp extends ConsumerStatefulWidget {
  const MoneyTalksApp({super.key});

  @override
  ConsumerState<MoneyTalksApp> createState() => _MoneyTalksAppState();
}

class _MoneyTalksAppState extends ConsumerState<MoneyTalksApp> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          children: [
            ?child,
            if (_showSplash)
              Positioned.fill(
                child: MoneyTalksAnimatedSplash(
                  onFinished: () {
                    if (mounted) setState(() => _showSplash = false);
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
