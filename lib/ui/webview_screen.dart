import 'dart:io';

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:webview_flutter/webview_flutter.dart';

import 'theme.dart';
import 'widgets.dart';

/// 在应用内置网页窗口中打开链接，不跳出到系统浏览器：
/// - Android：进入应用内页面 [LinkWebViewScreen]，用系统 WebView 内嵌显示；
/// - Windows：由应用自己创建一个 WebView2 窗口（`desktop_webview_window`）；
/// - 其它平台：复制链接。
///
/// 只有用户主动点击链接时才会联网加载对应页面。
Future<void> openInAppWebView(
  BuildContext context, {
  required String title,
  required String url,
  required String dataDir,
}) async {
  if (Platform.isAndroid) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LinkWebViewScreen(title: title, url: url),
      ),
    );
    return;
  }
  if (Platform.isWindows) {
    try {
      final available = await WebviewWindow.isWebviewAvailable();
      if (!available) {
        await Clipboard.setData(ClipboardData(text: url));
        if (context.mounted) {
          toast(context, '未检测到 WebView2 运行时，链接已复制：$url', error: true);
        }
        return;
      }
      final webview = await WebviewWindow.create(
        configuration: CreateConfiguration(
          title: '$title · 证件与材料档案管家',
          titleBarHeight: 0,
          titleBarTopPadding: 0,
          windowWidth: 1080,
          windowHeight: 660,
          windowPosX: 130,
          windowPosY: 30,
          useWindowPositionAndSize: true,
          userDataFolderWindows: p.join(dataDir, 'webview2'),
        ),
      );
      webview.launch(url);
      await webview.bringToForeground();
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) {
        toast(context, '无法打开内置网页窗口（可能缺少 WebView2 运行时），链接已复制：$url',
            error: true);
      }
    }
    return;
  }
  await Clipboard.setData(ClipboardData(text: url));
  if (context.mounted) toast(context, '已复制链接：$url');
}

/// Android 端的内嵌网页页面：标题栏（返回 / 刷新 / 复制链接）+ 进度条 + 系统 WebView + 底部导航。
class LinkWebViewScreen extends StatefulWidget {
  final String title;
  final String url;

  const LinkWebViewScreen({
    super.key,
    required this.title,
    required this.url,
  });

  @override
  State<LinkWebViewScreen> createState() => _LinkWebViewScreenState();
}

class _LinkWebViewScreenState extends State<LinkWebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _failed = false;
  double _progress = 0;
  String _errorText = '';
  late String _currentUrl;
  bool _canBack = false;
  bool _canForward = false;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.url;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..enableZoom(true)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (req) {
          final u = req.url;
          if (u.startsWith('http://') || u.startsWith('https://')) {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;
        },
        onPageStarted: (url) {
          if (!mounted) return;
          setState(() {
            _loading = true;
            _failed = false;
            _progress = 0;
            if (url.isNotEmpty) _currentUrl = url;
          });
        },
        onProgress: (progress) {
          if (!mounted) return;
          setState(() => _progress = progress.clamp(0, 100) / 100);
        },
        onPageFinished: (url) async {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _failed = false;
            _progress = 1;
            if (url.isNotEmpty) _currentUrl = url;
          });
          await _syncNavState();
        },
        onUrlChange: (change) {
          final u = change.url;
          if (u != null && u.isNotEmpty && mounted) {
            setState(() => _currentUrl = u);
          }
        },
        onWebResourceError: (error) {
          if (!mounted) return;
          if (error.isForMainFrame == false) return;
          setState(() {
            _loading = false;
            _failed = true;
            _errorText = error.description;
          });
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _currentUrl));
    if (mounted) toast(context, '已复制链接：$_currentUrl');
  }

  Future<void> _syncNavState() async {
    try {
      final back = await _controller.canGoBack();
      final forward = await _controller.canGoForward();
      if (!mounted) return;
      setState(() {
        _canBack = back;
        _canForward = forward;
      });
    } catch (_) {}
  }

  Future<void> _webBack() async {
    try {
      if (await _controller.canGoBack()) await _controller.goBack();
    } catch (_) {}
  }

  Future<void> _webForward() async {
    try {
      if (await _controller.canGoForward()) await _controller.goForward();
    } catch (_) {}
  }

  Future<void> _reload() async {
    setState(() {
      _failed = false;
      _loading = true;
      _progress = 0;
    });
    try {
      await _controller.loadRequest(Uri.parse(widget.url));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        try {
          if (await _controller.canGoBack()) {
            await _controller.goBack();
            return;
          }
        } catch (_) {}
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(context),
              SizedBox(
                height: 3,
                child: _loading
                    ? LinearProgressIndicator(
                        value: _progress > 0.02 && _progress < 1
                            ? _progress
                            : null,
                        minHeight: 3,
                        backgroundColor: AppColors.soft,
                        color: AppColors.primary,
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(child: _buildBody()),
              _buildBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: '返回',
            icon: const Icon(Icons.arrow_back, size: 21),
            color: AppColors.ink,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Icon(Icons.lock_outline,
                          size: 10, color: AppColors.primary),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _currentUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.sub),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _loading ? null : _reload,
            tooltip: '刷新',
            icon: const Icon(Icons.refresh, size: 20),
            color: AppColors.sub,
          ),
          IconButton(
            onPressed: _copyLink,
            tooltip: '复制链接',
            icon: const Icon(Icons.copy_outlined, size: 18),
            color: AppColors.sub,
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_failed) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.wifi_off_rounded,
                      size: 28, color: AppColors.primary),
                ),
                const SizedBox(height: 16),
                const Text('网页暂时打不开',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink)),
                const SizedBox(height: 8),
                const Text(
                  '请检查网络连接后重试。核心功能完全离线可用，不受影响。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.sub, height: 1.55),
                ),
                if (_errorText.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorText,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.faint, height: 1.45),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh, size: 17),
                      label: const Text('重新加载'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _copyLink,
                      icon: const Icon(Icons.copy_outlined, size: 16),
                      label: const Text('复制链接'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return WebViewWidget(controller: _controller);
  }

  Widget _buildBottomBar() {
    return Container(
      height: 46,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _WebNavBtn(
              icon: Icons.chevron_left,
              label: '后退',
              enabled: _canBack,
              onTap: _webBack,
            ),
          ),
          Expanded(
            child: _WebNavBtn(
              icon: Icons.home_outlined,
              label: '回到主页',
              enabled: true,
              onTap: _reload,
            ),
          ),
          Expanded(
            child: _WebNavBtn(
              icon: Icons.chevron_right,
              label: '前进',
              enabled: _canForward,
              onTap: _webForward,
            ),
          ),
        ],
      ),
    );
  }
}

class _WebNavBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _WebNavBtn({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = enabled ? AppColors.ink : AppColors.faint;
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: color),
            ),
          ),
        ],
      ),
    );
  }
}
