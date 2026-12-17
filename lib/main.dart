import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/store.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.init();
  runApp(DocVaultApp(store: store));
}

class DocVaultApp extends StatelessWidget {
  final AppStore store;
  const DocVaultApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    // 主题色变化时整棵树（含 MaterialApp 主题）一起重建
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        AppColors.usePalette(store.settings.theme);
        return MaterialApp(
          title: '证件与材料档案管家',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(builder: (context) {
            if (store.loading) return const _SplashView();
            if (store.initError != null) {
              return _ErrorView(message: store.initError!, onRetry: store.init);
            }
            return AppShell(store: store);
          }),
        );
      },
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 68),
            const SizedBox(height: 20),
            const Text('证件与材料档案管家',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(height: 6),
            const Text('离线 · 本地存储 · 不联网',
                style: TextStyle(fontSize: 12.5, color: AppColors.sub)),
            const SizedBox(height: 22),
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 42, color: AppColors.red),
                const SizedBox(height: 14),
                const Text('启动失败，无法读取数据目录',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink)),
                const SizedBox(height: 8),
                SelectableText(message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.sub)),
                const SizedBox(height: 18),
                FilledButton(onPressed: () => onRetry(), child: const Text('重试')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
