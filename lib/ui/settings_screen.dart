import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../core/about_info.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'file_actions.dart';
import 'theme.dart';
import 'webview_screen.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  final AppStore store;
  const SettingsScreen({super.key, required this.store});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _working = false;

  AppStore get store => widget.store;

  Future<void> _changeDir() async {
    final dir = await pickLocalDirectory();
    if (!mounted) return;
    if (dir == null) {
      toast(context, '没有选择目录（或当前设备不支持选择文件夹）');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: '切换数据目录？',
      message: '会把当前的数据（db.json、vault.json、附件）复制到：\n$dir\n\n之后程序都从新目录读写；原目录里的文件保持不动，可自行备份或删除。',
      confirmText: '切换并复制',
    );
    if (!ok || !mounted) return;
    setState(() => _working = true);
    try {
      await store.changeDataDir(dir);
      if (mounted) toast(context, '数据目录已切换到：${store.dataDirPath}');
    } catch (e) {
      if (mounted) toast(context, '切换失败：$e', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _useDefaultDir() async {
    final ok = await confirmDialog(
      context,
      title: '恢复默认数据目录？',
      message: '默认目录是：\n${p.join(store.supportDir, 'data')}\n\n当前数据会复制过去，之后从默认目录读写。',
      confirmText: '恢复默认',
    );
    if (!ok || !mounted) return;
    setState(() => _working = true);
    try {
      await store.useDefaultDataDir();
      if (mounted) toast(context, '已恢复默认数据目录');
    } catch (e) {
      if (mounted) toast(context, '操作失败：$e', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _enablePortable() async {
    if (!Platform.isWindows) {
      toast(context, '绿色便携模式仅适用于 Windows 桌面版');
      return;
    }
    final target = store.portableDir;
    if (p.equals(p.normalize(target), p.normalize(store.dataDirPath))) {
      toast(context, '当前已经是便携模式');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: '启用绿色便携模式？',
      message: '数据会复制到程序旁边的 docvault-data 文件夹：\n$target\n\n'
          '以后把整个程序文件夹拷进 U 盘或别的电脑就能直接带着走；如果程序放在 Program Files 里可能没有写入权限，建议放在 E 盘或 U 盘等可写位置。',
      confirmText: '启用便携模式',
    );
    if (!ok || !mounted) return;
    setState(() => _working = true);
    try {
      await store.changeDataDir(target);
      if (mounted) toast(context, '已启用便携模式：${store.dataDirPath}');
    } catch (e) {
      if (mounted) toast(context, '启用失败：$e', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _backupNow() async {
    setState(() => _working = true);
    try {
      final res = store.exportBackupToExports();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('备份完成'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${res.filename}\n${fmtBytes(res.size)} · ${res.fileCount} 个附件',
                    style: const TextStyle(fontSize: 13, color: AppColors.sub, height: 1.5)),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.soft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: SelectableText(res.path,
                      style: const TextStyle(fontSize: 12, color: AppColors.sub)),
                ),
                const SizedBox(height: 10),
                const Text(
                  '备份里包含 db.json、加密后的 vault.json 和全部附件；如果密码库已经创建，vault.json 本身仍是密文，可以放心放进网盘或 U 盘。',
                  style: TextStyle(fontSize: 12, color: AppColors.faint, height: 1.55),
                ),
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () async {
                await revealLocalPath(ctx, res.path);
              },
              child: const Text('打开所在文件夹'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) toast(context, '备份失败：$e', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _saveBackupAs() async {
    try {
      final bytes = store.buildBackupBytes();
      final saved = await saveUserBytes(
          context, store, bytes, '备份_${stamp()}.zip');
      if (saved != null && mounted) {
        toast(context, '已另存备份：$saved');
      }
    } catch (e) {
      if (mounted) toast(context, '另存失败：$e', error: true);
    }
  }

  Future<void> _restoreBackup() async {
    final picked = await pickSingleFileBytes();
    if (picked == null || !mounted) return;
    final ok = await confirmDialog(
      context,
      title: '从备份恢复？',
      message: '会用备份里的内容替换当前的证件、材料包、提醒、应急卡和附件；'
          '如果备份里包含 vault.json，密码库也会被替换并回到锁定状态。当前数据未备份的部分会丢失。',
      confirmText: '恢复备份',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _working = true);
    try {
      final msg = await store.restoreBackupBytes(picked.bytes);
      if (mounted) toast(context, msg);
    } catch (e) {
      if (mounted) toast(context, '恢复失败：$e', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _importLegacy() async {
    final dir = await pickLocalDirectory();
    if (dir == null || !mounted) return;
    final ok = await confirmDialog(
      context,
      title: '导入旧版 doc-vault 数据？',
      message: '会从所选目录读取 db.json、vault.json 和 files 文件夹，覆盖当前数据。\n\n'
          '请选择旧版项目的 data 文件夹（例如 E:\\Projects\\doc-vault\\data）。当前数据请先做一次备份。',
      confirmText: '导入并覆盖',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _working = true);
    try {
      final msg = await store.importLegacyDataDir(dir);
      if (mounted) {
        setState(() => _working = false);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('导入完成'),
            content: Text('$msg\n\n如果旧数据里有密码库，请到「密码库」用原来的主密码解锁。',
                style: const TextStyle(fontSize: 13.5, height: 1.6)),
            actions: [
              FilledButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('知道了')),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) toast(context, '导入失败：$e', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final warnOptions = {15, 30, 60, 90, store.settings.warnDays}.toList()..sort();
    final dirMode = store.isPortable
        ? '绿色便携模式（程序旁的 docvault-data 文件夹）'
        : (p.equals(p.normalize(store.dataDirPath), p.normalize(p.join(store.supportDir, 'data')))
            ? '默认应用数据目录'
            : '自定义数据目录');
    final dataSize = store.computeDataBytes();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 44),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeader(
              title: '设置与备份',
              subtitle: '数据完全放在本机，没有账号、没有云同步。备份和迁移都由你自己掌握。',
            ),

            /* 外观 / 主题色 */
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader('主题色'),
                  const SizedBox(height: 6),
                  const Text(
                    '挑一个顺眼的主题色，立即生效并自动记住。按钮、高亮、进度条和主视觉会整体换色。',
                    style: TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.6),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final p in kAppPalettes)
                        _ThemeSwatch(
                          palette: p,
                          selected: store.settings.theme == p.key,
                          onTap: () async {
                            if (store.settings.theme == p.key) return;
                            await store.setTheme(p.key);
                            if (context.mounted) {
                              toast(context, '已切换主题色：${p.name}');
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            /* 数据目录 */
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader('数据存储位置'),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFD),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(builder: (ctx, c) {
                          final pathBlock = Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(Icons.folder_outlined,
                                    size: 18, color: AppColors.primary),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SelectableText(
                                  store.dataDirPath,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink),
                                ),
                              ),
                            ],
                          );
                          final badge = AppBadge(dirMode,
                              fg: store.isPortable ? AppColors.green : AppColors.primary,
                              bg: store.isPortable
                                  ? AppColors.greenSoft
                                  : AppColors.primarySoft);
                          if (c.maxWidth < 430) {
                            // 手机竖屏：徽标换到路径下方，路径不再被挤成很窄的一列
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [pathBlock, const SizedBox(height: 8), badge],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: pathBlock),
                              const SizedBox(width: 8),
                              badge,
                            ],
                          );
                        }),
                        const SizedBox(height: 8),
                        Text(
                          '占用 ${fmtBytes(dataSize)} · ${store.documents.length} 件证件 · '
                          '${store.packages.length} 个材料包 · ${store.reminders.length} 条提醒',
                          style: const TextStyle(fontSize: 12, color: AppColors.sub),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '目录里有什么：db.json（证件 / 材料包 / 提醒 / 应急卡）、'
                    'vault.json（加密后的密码库，看不到明文）、files（上传的附件副本）、'
                    'exports（导出的材料包 ZIP 和备份）。',
                    style: TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.6),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => revealLocalPath(context, store.dataDirPath),
                        icon: const Icon(Icons.folder_open_outlined, size: 17),
                        label: const Text('打开目录'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _working ? null : _changeDir,
                        icon: const Icon(Icons.drive_folder_upload_outlined, size: 17),
                        label: const Text('更改数据目录…'),
                      ),
                      if (store.isPortable ||
                          !p.equals(
                              p.normalize(store.dataDirPath),
                              p.normalize(p.join(store.supportDir, 'data'))))
                        OutlinedButton.icon(
                          onPressed: _working ? null : _useDefaultDir,
                          icon: const Icon(Icons.settings_backup_restore_outlined, size: 17),
                          label: const Text('恢复默认目录'),
                        ),
                    ],
                  ),
                  if (Platform.isWindows) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.greenSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.usb_outlined, size: 18, color: AppColors.green),
                              SizedBox(width: 8),
                              Text('绿色便携模式',
                                  style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.green)),
                            ],
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            '数据放进程序旁边的 docvault-data 文件夹，整个文件夹拷到 U 盘就能带走；'
                            'C 盘默认目录不落任何数据。如果程序旁的 docvault-data 文件夹存在，启动时会自动识别。',
                            style: TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.6),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _working || store.isPortable ? null : _enablePortable,
                            icon: const Icon(Icons.usb_outlined, size: 17),
                            label: Text(store.isPortable ? '已在便携模式' : '启用便携模式（数据放程序旁）'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            /* 提醒设置 */
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader('到期提醒'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('证件到期前多少天开始在「总览」里提醒',
                            style: TextStyle(fontSize: 13.5, color: AppColors.ink)),
                      ),
                      SizedBox(
                        width: 110,
                        child: DropdownButtonFormField<int>(
                          value: store.settings.warnDays,
                          items: [
                            for (final d in warnOptions)
                              DropdownMenuItem(value: d, child: Text('$d 天')),
                          ],
                          onChanged: (v) async {
                            if (v == null) return;
                            await store.setWarnDays(v);
                            if (context.mounted) toast(context, '已设置为提前 $v 天提醒');
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            /* 备份与恢复 */
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader('备份与恢复'),
                  const SizedBox(height: 10),
                  const Text(
                    '建议定期点一次「立即备份」，把 ZIP 存到 U 盘、移动硬盘或网盘。'
                    '备份包含全部数据和附件；密码库在备份里依然是密文，需要原主密码才能解开。',
                    style: TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.6),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _working ? null : _backupNow,
                        icon: const Icon(Icons.backup_outlined, size: 17),
                        label: const Text('立即备份全部数据'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _working ? null : _saveBackupAs,
                        icon: const Icon(Icons.save_alt_outlined, size: 17),
                        label: const Text('另存备份到…'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _working ? null : _restoreBackup,
                        icon: const Icon(Icons.restore_outlined, size: 17),
                        label: const Text('从备份 ZIP 恢复…'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: AppColors.line),
                  const SizedBox(height: 14),
                  const Text('从旧版迁移',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink)),
                  const SizedBox(height: 5),
                  const Text(
                    '之前用浏览器版 doc-vault 存的数据都在它的 data 文件夹里，可以一键复制过来。',
                    style: TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.55),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _working ? null : _importLegacy,
                    icon: const Icon(Icons.drive_file_move_outlined, size: 17),
                    label: const Text('导入旧版 doc-vault 数据目录…'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            /* 关于 */
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader('关于'),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: AppColors.gradient,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.verified_user_outlined,
                            size: 21, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(kAppName,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink)),
                            SizedBox(height: 3),
                            Text('版本 v$kAppVersion · 免费开源 · 离线运行',
                                style: TextStyle(
                                    fontSize: 12, color: AppColors.sub)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '离线运行：证件、材料包、密码库等数据只存在本机，不会自动上传或同步，也没有统计与账号系统。'
                    '只有你主动点击下方网址时，才会在内嵌网页窗口里加载对应网站。'
                    '密码库使用 scrypt 派生密钥、每条账号单独 AES-256-GCM 加密；'
                    '主密码不落盘，忘记后无法找回。',
                    style: TextStyle(
                        fontSize: 12.5, color: AppColors.sub, height: 1.6),
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.line),
                  const SizedBox(height: 14),
                  const Text('开源仓库',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink)),
                  const SizedBox(height: 6),
                  _AboutLinkRow(
                    icon: Icons.code,
                    label: 'GitHub',
                    value: kRepoLabel,
                    url: kRepoUrl,
                    copyText: kRepoUrl,
                    dataDir: store.supportDir,
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: AppColors.line),
                  const SizedBox(height: 14),
                  const Text('关于作者 · 关注我',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink)),
                  const SizedBox(height: 5),
                  const Text(
                    '如果这个项目帮到了你，欢迎逛逛我的网站、关注公众号与视频号，'
                    '或把项目分享给需要的朋友。点击蓝色网址会在应用内网页窗口直接打开。',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.sub, height: 1.55),
                  ),
                  const SizedBox(height: 8),
                  _AboutLinkRow(
                    icon: Icons.language_outlined,
                    label: '个人网站',
                    value: kAuthorSiteLabel,
                    url: kAuthorSite,
                    copyText: kAuthorSite,
                    dataDir: store.supportDir,
                  ),
                  _AboutLinkRow(
                    icon: Icons.shopping_bag_outlined,
                    label: 'AI 订阅站',
                    value: kAiShopLabel,
                    url: kAiShopUrl,
                    copyText: kAiShopUrl,
                    dataDir: store.supportDir,
                  ),
                  const _AboutLinkRow(
                    icon: Icons.campaign_outlined,
                    label: '微信公众号',
                    value: kOfficialAccount,
                    copyText: kOfficialAccount,
                  ),
                  const _AboutLinkRow(
                    icon: Icons.play_circle_outline,
                    label: '视频号',
                    value: kVideoChannel,
                    copyText: kVideoChannel,
                  ),
                  const _AboutLinkRow(
                    icon: Icons.chat_bubble_outline,
                    label: '个人微信',
                    value: kAuthorWechat,
                    copyText: kAuthorWechat,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '作者 dongweiq · 欢迎提 Issue 与 PR',
                    style: TextStyle(fontSize: 11.5, color: AppColors.faint),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeSwatch({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? palette.primarySoft : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? palette.primary : AppColors.line,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  gradient: palette.gradient,
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 9),
              Text(palette.name,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? palette.primaryDark : AppColors.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutLinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  /// 可点击后用系统浏览器打开的地址；为空时仅展示与复制。
  final String? url;

  /// 点击复制按钮时写入剪贴板的内容，默认用 url 或 value。
  final String? copyText;

  /// 应用数据目录（Windows 下内置网页窗口的 WebView2 用户数据放在这里）。
  final String dataDir;

  const _AboutLinkRow({
    required this.icon,
    required this.label,
    required this.value,
    this.url,
    this.copyText,
    this.dataDir = '',
  });

  Future<void> _copy(BuildContext context) async {
    final text = copyText ?? url ?? value;
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) toast(context, '已复制$label：$text');
  }

  @override
  Widget build(BuildContext context) {
    final openable = url != null;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: AppColors.primary),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.sub,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: openable ? AppColors.primary : AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
          if (openable)
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(Icons.open_in_new, size: 15, color: AppColors.sub),
            ),
          IconButton(
            onPressed: () => _copy(context),
            tooltip: '复制$label',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: const Icon(Icons.copy_outlined,
                size: 16, color: AppColors.sub),
          ),
        ],
      ),
    );
    if (!openable) return row;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => openInAppWebView(
          context,
          title: label,
          url: url!,
          dataDir: dataDir,
        ),
        borderRadius: BorderRadius.circular(10),
        child: row,
      ),
    );
  }
}
