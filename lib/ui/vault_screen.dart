import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/crypto.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'file_actions.dart';
import 'theme.dart';
import 'widgets.dart';

const kVaultCats = [
  '网站/App账号',
  '银行金融',
  '邮箱',
  '社交聊天',
  '工作/系统',
  '设备与WiFi',
  '身份资料',
  '其他',
];

IconData _vaultCatIcon(String c) {
  switch (c) {
    case '银行金融':
      return Icons.account_balance_outlined;
    case '邮箱':
      return Icons.alternate_email;
    case '社交聊天':
      return Icons.chat_bubble_outline;
    case '工作/系统':
      return Icons.work_outline;
    case '设备与WiFi':
      return Icons.wifi;
    case '身份资料':
      return Icons.badge_outlined;
    case '网站/App账号':
      return Icons.language;
    default:
      return Icons.key_outlined;
  }
}

class VaultScreen extends StatelessWidget {
  final AppStore store;
  const VaultScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    if (!store.vault.exists) return _VaultSetupView(store: store);
    if (!store.vault.unlocked) return _VaultUnlockView(store: store);
    return _VaultUnlockedView(store: store);
  }
}

/* ============================== 主密码强度条 ============================== */

class _StrengthBar extends StatelessWidget {
  final String password;
  final bool compact;
  const _StrengthBar(this.password, {this.compact = false});

  @override
  Widget build(BuildContext context) {
    final score = passwordStrength(password);
    final colors = [
      const Color(0xFFDCE3EC),
      AppColors.red,
      AppColors.amber,
      AppColors.primary,
      AppColors.green,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 4; i++) ...[
              Expanded(
                child: Container(
                  height: compact ? 4 : 5,
                  decoration: BoxDecoration(
                    color: i <= score ? colors[score] : const Color(0xFFE4E9F0),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (i < 4) const SizedBox(width: 4),
            ],
          ],
        ),
        const SizedBox(height: 5),
        Text(
          password.isEmpty ? '输入密码后显示强度' : '密码强度：${strengthLabel(score)}',
          style: TextStyle(
            fontSize: 12,
            color: score >= 3 ? AppColors.green : AppColors.sub,
          ),
        ),
      ],
    );
  }
}

/* ============================== 创建密码库 ============================== */

class _VaultSetupView extends StatefulWidget {
  final AppStore store;
  const _VaultSetupView({required this.store});

  @override
  State<_VaultSetupView> createState() => _VaultSetupViewState();
}

class _VaultSetupViewState extends State<_VaultSetupView> {
  final _pw = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final pw = _pw.text;
    if (pw.length < 8) {
      setState(() => _error = '主密码至少需要 8 位');
      return;
    }
    if (pw != _confirm.text) {
      setState(() => _error = '两次输入的主密码不一致');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    try {
      await widget.store.vaultCreate(pw);
      if (mounted) toast(context, '密码库已创建，可以开始添加账号了');
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 40, 30, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageHeader(
                title: '密码库',
                subtitle: '不联网、不同步。主密码只在解锁时使用，不会保存在任何地方。',
              ),
              AppCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.lock_outline,
                              color: AppColors.primary, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('创建密码库',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink)),
                              SizedBox(height: 3),
                              Text('设置一个主密码作为唯一入口',
                                  style: TextStyle(fontSize: 12.5, color: AppColors.sub)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.soft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _BulletLine('每条账号用 AES-256-GCM 单独加密，密钥由主密码经 scrypt 派生'),
                          SizedBox(height: 4),
                          _BulletLine('磁盘上的 vault.json 里看不到任何明文网址、账号或密码'),
                          SizedBox(height: 4),
                          _BulletLine('主密码不保存，忘记后无法找回，请务必牢记'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    FormFieldWrap(
                      '主密码',
                      TextField(
                        controller: _pw,
                        obscureText: _obscure,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: '至少 8 位，建议混合大小写、数字和符号',
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => _obscure = !_obscure),
                            icon: Icon(
                                _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                size: 19),
                          ),
                        ),
                      ),
                      required: true,
                    ),
                    const SizedBox(height: 8),
                    _StrengthBar(_pw.text),
                    const SizedBox(height: 16),
                    FormFieldWrap(
                      '确认主密码',
                      TextField(
                        controller: _confirm,
                        obscureText: _obscure,
                        onSubmitted: (_) => _create(),
                        decoration: const InputDecoration(hintText: '再输入一遍主密码'),
                      ),
                      required: true,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _ErrorBox(_error!),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _create,
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.lock_outline, size: 18),
                        label: Text(_busy ? '正在创建…' : '创建密码库'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  final String text;
  const _BulletLine(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Icon(Icons.circle, size: 5, color: AppColors.primary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: const TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.55)),
        ),
      ],
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String text;
  const _ErrorBox(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.redSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 16, color: AppColors.red),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 12.5, color: AppColors.red, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

/* ============================== 解锁 ============================== */

class _VaultUnlockView extends StatefulWidget {
  final AppStore store;
  const _VaultUnlockView({required this.store});

  @override
  State<_VaultUnlockView> createState() => _VaultUnlockViewState();
}

class _VaultUnlockViewState extends State<_VaultUnlockView> {
  final _pw = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_pw.text.isEmpty) {
      setState(() => _error = '请输入主密码');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    try {
      await widget.store.vaultUnlock(_pw.text);
    } on VaultAuthException {
      if (mounted) {
        setState(() {
          _error = '主密码不正确';
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _busy = false;
        });
      }
    }
  }

  Future<void> _importBackup() async {
    final picked = await pickSingleFileBytes();
    if (picked == null || !mounted) return;
    final ok = await confirmDialog(
      context,
      title: '导入加密备份？',
      message: '会用备份覆盖当前的密码库文件，并回到锁定状态。'
          '只要记得那份备份的主密码，就能正常解锁。',
      confirmText: '导入',
    );
    if (!ok || !mounted) return;
    try {
      final text = utf8.decode(picked.bytes);
      final n = widget.store.vaultImport(text);
      if (mounted) toast(context, '已导入密码库备份（$n 条记录），请用对应主密码解锁');
    } catch (e) {
      if (mounted) toast(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 40, 30, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageHeader(
                title: '密码库',
                subtitle: '密码库处于锁定状态，输入主密码后才能查看已保存的账号。',
              ),
              AppCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.amberSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.lock_outline,
                              color: AppColors.amber, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('密码库已锁定',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ink)),
                              SizedBox(height: 3),
                              Text('主密码没有保存在文件里，只能由你输入',
                                  style: TextStyle(fontSize: 12.5, color: AppColors.sub)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FormFieldWrap(
                      '主密码',
                      TextField(
                        controller: _pw,
                        obscureText: _obscure,
                        autofocus: true,
                        onSubmitted: (_) => _unlock(),
                        decoration: InputDecoration(
                          hintText: '输入主密码解锁',
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => _obscure = !_obscure),
                            icon: Icon(
                                _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                size: 19),
                          ),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _ErrorBox(_error!),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _unlock,
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.lock_open_outlined, size: 18),
                        label: Text(_busy ? '正在解锁…' : '解锁密码库'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton.icon(
                        onPressed: _busy ? null : _importBackup,
                        icon: const Icon(Icons.file_open_outlined, size: 16),
                        label: const Text('导入加密备份文件'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ============================== 已解锁 ============================== */

class _VaultUnlockedView extends StatefulWidget {
  final AppStore store;
  const _VaultUnlockedView({required this.store});

  @override
  State<_VaultUnlockedView> createState() => _VaultUnlockedViewState();
}

class _VaultUnlockedViewState extends State<_VaultUnlockedView> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _cat = '全部';
  final Set<String> _revealed = {};

  AppStore get store => widget.store;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) toast(context, '已复制$what');
  }

  Future<void> _exportEncrypted() async {
    try {
      final bytes = store.vaultExportEncrypted();
      final name = '密码库备份_${stamp()}.json';
      final saved = await saveUserBytes(context, store, bytes, name);
      if (saved == null) return;
      if (mounted) {
        toast(context, '已导出加密备份：$saved');
      }
    } catch (e) {
      if (mounted) toast(context, '导出失败：$e', error: true);
    }
  }

  Future<void> _importBackup() async {
    final picked = await pickSingleFileBytes();
    if (picked == null || !mounted) return;
    final ok = await confirmDialog(
      context,
      title: '导入加密备份？',
      message: '会用备份覆盖当前密码库并立即锁定。当前库里的账号如果没另存备份，将被替换掉。',
      confirmText: '导入并锁定',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      final text = utf8.decode(picked.bytes);
      final n = store.vaultImport(text);
      if (mounted) toast(context, '已导入备份（$n 条记录），请重新解锁');
    } catch (e) {
      if (mounted) toast(context, '$e', error: true);
    }
  }

  Future<void> _changePassword() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ChangePasswordDialog(store: store),
    );
  }

  Future<void> _exportCsv() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ExportCsvDialog(store: store),
    );
  }

  Future<void> _deleteItem(VaultEntry e) async {
    final ok = await confirmDialog(
      context,
      title: '删除账号「${e.title}」？',
      message: '删除后无法恢复（除非你有更早的加密备份）。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    await store.vaultDelete(e.id);
    if (mounted) toast(context, '已删除「${e.title}」');
  }

  @override
  Widget build(BuildContext context) {
    final all = store.vault.entries;
    final q = _query.trim().toLowerCase();
    final items = all.where((e) {
      if (_cat != '全部' && e.category != _cat) return false;
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.username.toLowerCase().contains(q) ||
          e.url.toLowerCase().contains(q) ||
          e.note.toLowerCase().contains(q);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: '密码库',
            subtitle: '已解锁 · 共 ${all.length} 条账号 · 加密保存在本机 vault.json，全程不联网',
            actions: [
              OutlinedButton.icon(
                onPressed: () => store.vaultLock(),
                icon: const Icon(Icons.lock_outline, size: 17),
                label: const Text('锁定'),
              ),
              PopupMenuButton<String>(
                tooltip: '备份与安全',
                offset: const Offset(0, 46),
                child: IgnorePointer(
                  child: OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.shield_outlined, size: 17),
                    label: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('备份与安全'),
                        SizedBox(width: 2),
                        Icon(Icons.expand_more, size: 18),
                      ],
                    ),
                  ),
                ),
                onSelected: (v) {
                  if (v == 'export') _exportEncrypted();
                  if (v == 'import') _importBackup();
                  if (v == 'change') _changePassword();
                  if (v == 'csv') _exportCsv();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'export',
                    child: _MenuRow(Icons.save_alt_outlined, '导出加密备份（JSON）'),
                  ),
                  PopupMenuItem(
                    value: 'import',
                    child: _MenuRow(Icons.restore_page_outlined, '导入备份并恢复'),
                  ),
                  PopupMenuDivider(height: 8),
                  PopupMenuItem(
                    value: 'change',
                    child: _MenuRow(Icons.password_outlined, '修改主密码'),
                  ),
                  PopupMenuItem(
                    value: 'csv',
                    child: _MenuRow(Icons.table_view_outlined, '导出明文 CSV（需再次验证）',
                        color: AppColors.red),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => _VaultItemDialog(store: store),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增账号'),
              ),
            ],
          ),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: '搜索名称、账号、网址或备注…',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in ['全部', ...kVaultCats])
                        ChoiceChip(
                          label: Text(c),
                          selected: _cat == c,
                          onSelected: (_) => setState(() => _cat = c),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (all.isEmpty)
            EmptyHint(
              icon: Icons.key_outlined,
              title: '密码库里还没有账号',
              desc: '把网站、银行、邮箱、WiFi 等账号收进来，每条都单独加密。',
              action: FilledButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => _VaultItemDialog(store: store),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增第一条账号'),
              ),
            )
          else if (items.isEmpty)
            const EmptyHint(
              icon: Icons.search_off,
              title: '没有匹配的账号',
              desc: '换个关键词或类别试试。',
            )
          else
            LayoutBuilder(builder: (ctx, c) {
              final cols = c.maxWidth >= 1120
                  ? 3
                  : c.maxWidth >= 740
                      ? 2
                      : 1;
              const gap = 14.0;
              final w = ((c.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final e in items)
                    SizedBox(
                      width: w,
                      child: _VaultCard(
                        entry: e,
                        revealed: _revealed.contains(e.id),
                        onToggleReveal: () => setState(() {
                          if (!_revealed.add(e.id)) _revealed.remove(e.id);
                        }),
                        onCopy: _copy,
                        onEdit: () => showDialog<void>(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) => _VaultItemDialog(store: store, entry: e),
                        ),
                        onDelete: () => _deleteItem(e),
                      ),
                    ),
                ],
              );
            }),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _MenuRow(this.icon, this.text, {this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color ?? AppColors.sub),
        const SizedBox(width: 10),
        Text(text, style: TextStyle(fontSize: 13.5, color: color ?? AppColors.ink)),
      ],
    );
  }
}

class _VaultCard extends StatelessWidget {
  final VaultEntry entry;
  final bool revealed;
  final VoidCallback onToggleReveal;
  final Future<void> Function(String text, String what) onCopy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _VaultCard({
    required this.entry,
    required this.revealed,
    required this.onToggleReveal,
    required this.onCopy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final hasPw = entry.password.isNotEmpty;
    final dots = List.filled(min(entry.password.length, 12), '•').join();
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.purpleSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_vaultCatIcon(entry.category),
                    size: 20, color: AppColors.purple),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink)),
                    const SizedBox(height: 3),
                    AppBadge(entry.category, fg: AppColors.purple, bg: AppColors.purpleSoft),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '更多',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_horiz, size: 20),
                onSelected: (v) {
                  if (v == 'edit') onEdit();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: _MenuRow(Icons.edit_outlined, '编辑账号'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: _MenuRow(Icons.delete_outline, '删除账号', color: AppColors.red),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _InfoRow(
            icon: Icons.person_outline,
            label: '账号',
            value: entry.username.isEmpty ? '—' : entry.username,
            onCopy: entry.username.isEmpty
                ? null
                : () => onCopy(entry.username, '账号'),
          ),
          const SizedBox(height: 8),
          _InfoRow(
            icon: Icons.key_outlined,
            label: '密码',
            value: !hasPw ? '—' : (revealed ? entry.password : dots),
            mono: true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasPw)
                  IconButton(
                    onPressed: onToggleReveal,
                    icon: Icon(
                      revealed ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 18,
                    ),
                    tooltip: revealed ? '隐藏密码' : '显示密码',
                    visualDensity: VisualDensity.compact,
                  ),
                if (hasPw)
                  IconButton(
                    onPressed: () => onCopy(entry.password, '密码'),
                    icon: const Icon(Icons.copy_outlined, size: 17),
                    tooltip: '复制密码',
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            onCopy: null,
          ),
          if (entry.url.isNotEmpty) ...[
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.link_outlined,
              label: '网址',
              value: entry.url,
              onCopy: () => onCopy(entry.url, '网址'),
            ),
          ],
          if (entry.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.soft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(entry.note,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.5)),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onCopy;
  final bool mono;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.onCopy,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 2, top: 2, bottom: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.sub),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.faint)),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: mono ? 13 : 13,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w500,
                    fontFamily: mono ? 'Consolas' : null,
                    fontFamilyFallback: mono ? const ['monospace'] : null,
                    letterSpacing: mono ? 0.5 : 0,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
          if (onCopy != null)
            IconButton(
              onPressed: onCopy,
              icon: const Icon(Icons.copy_outlined, size: 17),
              tooltip: '复制',
              visualDensity: VisualDensity.compact,
            )
          else
            const SizedBox(width: 4),
        ],
      ),
    );
  }
}

/* ============================== 随机密码生成 ============================== */

String generateStrongPassword(int length,
    {bool upper = true, bool lower = true, bool digits = true, bool symbols = true}) {
  const up = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  const low = 'abcdefghijkmnpqrstuvwxyz';
  const dig = '23456789';
  const sym = r'!@#$%^&*-_=+?';
  final sets = <String>[];
  if (upper) sets.add(up);
  if (lower) sets.add(low);
  if (digits) sets.add(dig);
  if (symbols) sets.add(sym);
  if (sets.isEmpty) sets.add(low);
  final rnd = Random.secure();
  final chars = <String>[];
  for (final s in sets) {
    chars.add(s[rnd.nextInt(s.length)]);
  }
  final all = sets.join();
  while (chars.length < length) {
    chars.add(all[rnd.nextInt(all.length)]);
  }
  chars.shuffle(rnd);
  return chars.take(length).join();
}

/* ============================== 账号编辑弹窗 ============================== */

class _VaultItemDialog extends StatefulWidget {
  final AppStore store;
  final VaultEntry? entry;
  const _VaultItemDialog({required this.store, this.entry});

  @override
  State<_VaultItemDialog> createState() => _VaultItemDialogState();
}

class _VaultItemDialogState extends State<_VaultItemDialog> {
  late final TextEditingController _title;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _url;
  late final TextEditingController _note;
  late String _category;
  bool _obscure = true;
  bool _showGen = false;
  int _genLen = 16;
  bool _genUpper = true, _genLower = true, _genDigits = true, _genSymbols = true;
  String _genPw = '';
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.entry == null;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _title = TextEditingController(text: e?.title ?? '');
    _username = TextEditingController(text: e?.username ?? '');
    _password = TextEditingController(text: e?.password ?? '');
    _url = TextEditingController(text: e?.url ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _category = e?.category ?? kVaultCats.first;
    if (!kVaultCats.contains(_category)) _category = '其他';
    _genPw = _makeGen();
  }

  String _makeGen() => generateStrongPassword(_genLen,
      upper: _genUpper, lower: _genLower, digits: _genDigits, symbols: _genSymbols);

  @override
  void dispose() {
    _title.dispose();
    _username.dispose();
    _password.dispose();
    _url.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = '请填写名称');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final e = widget.entry ?? VaultEntry(id: '', createdAt: '', updatedAt: '');
      e
        ..title = _title.text.trim()
        ..category = _category
        ..username = _username.text.trim()
        ..password = _password.text
        ..url = _url.text.trim()
        ..note = _note.text.trim();
      if (_isNew) {
        await widget.store.vaultAdd(e);
      } else {
        await widget.store.vaultUpdate(e);
      }
      if (!mounted) return;
      toast(context, _isNew ? '已添加「${e.title}」' : '已保存「${e.title}」');
      Navigator.pop(context);
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = '$err';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogShell(
      title: _isNew ? '新增账号' : '编辑账号',
      subtitle: '保存时会用主密码派生的密钥单独加密这一条。',
      maxWidth: 600,
      body: LayoutBuilder(builder: (ctx, c) {
        final narrow = c.maxWidth < 460;
        Widget pair(Widget a, Widget b) => narrow
            ? Column(children: [a, const SizedBox(height: 14), b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: 14),
                Expanded(child: b),
              ]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            pair(
              FormFieldWrap(
                '名称',
                TextField(
                  controller: _title,
                  autofocus: _isNew,
                  decoration: const InputDecoration(hintText: '例如：招商银行 App / 公司邮箱'),
                ),
                required: true,
              ),
              FormFieldWrap(
                '类别',
                DropdownButtonFormField<String>(
                  value: _category,
                  isExpanded: true,
                  items: [
                    for (final c in kVaultCats) DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? '其他'),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FormFieldWrap(
              '账号 / 用户名',
              TextField(
                controller: _username,
                decoration: const InputDecoration(hintText: '手机号、邮箱或用户名（选填）'),
              ),
            ),
            const SizedBox(height: 14),
            FormFieldWrap(
              '密码',
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _password,
                    obscureText: _obscure,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                        fontFamily: 'Consolas',
                        fontFamilyFallback: [
                          'Consolas',
                          'Roboto',
                          'Microsoft YaHei',
                          'PingFang SC',
                          'sans-serif',
                        ],
                        letterSpacing: 0.6),
                    decoration: InputDecoration(
                      hintText: '输入或生成一个强密码',
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            size: 19),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _StrengthBar(_password.text),
                ],
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _showGen = !_showGen;
                if (_showGen) _genPw = _makeGen();
              }),
              icon: Icon(_showGen ? Icons.expand_less : Icons.auto_awesome_outlined, size: 17),
              label: Text(_showGen ? '收起密码生成器' : '用生成器生成强密码'),
            ),
            if (_showGen) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFD),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: SelectableText(
                              _genPw,
                              style: const TextStyle(
                                fontSize: 15,
                                fontFamily: 'Consolas',
                                letterSpacing: 1.0,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => setState(() => _genPw = _makeGen()),
                          icon: const Icon(Icons.refresh, size: 20),
                          tooltip: '换一个',
                        ),
                        FilledButton(
                          onPressed: () => setState(() {
                            _password.text = _genPw;
                            _obscure = false;
                          }),
                          child: const Text('使用'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text('长度', style: TextStyle(fontSize: 12.5, color: AppColors.sub)),
                        Expanded(
                          child: Slider(
                            value: _genLen.toDouble(),
                            min: 8,
                            max: 32,
                            divisions: 24,
                            label: '$_genLen 位',
                            onChanged: (v) => setState(() {
                              _genLen = v.round();
                              _genPw = _makeGen();
                            }),
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text('$_genLen',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _GenChip('大写 A-Z', _genUpper, (v) {
                          _genUpper = v;
                          _genPw = _makeGen();
                        }),
                        _GenChip('小写 a-z', _genLower, (v) {
                          _genLower = v;
                          _genPw = _makeGen();
                        }),
                        _GenChip('数字 0-9', _genDigits, (v) {
                          _genDigits = v;
                          _genPw = _makeGen();
                        }),
                        _GenChip('符号', _genSymbols, (v) {
                          _genSymbols = v;
                          _genPw = _makeGen();
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            FormFieldWrap(
              '网址',
              TextField(
                controller: _url,
                decoration: const InputDecoration(hintText: '例如：https://www.example.com（选填）'),
              ),
            ),
            const SizedBox(height: 14),
            FormFieldWrap(
              '备注',
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: const InputDecoration(hintText: '密保问题、绑定手机号等（选填）'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _ErrorBox(_error!),
            ],
          ],
        );
      }),
      actions: [
        OutlinedButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(_isNew ? '保存账号' : '保存修改'),
        ),
      ],
    );
  }
}

class _GenChip extends StatefulWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _GenChip(this.label, this.value, this.onChanged);

  @override
  State<_GenChip> createState() => _GenChipState();
}

class _GenChipState extends State<_GenChip> {
  late bool _v = widget.value;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(widget.label),
      selected: _v,
      onSelected: (v) {
        setState(() => _v = v);
        widget.onChanged(v);
      },
    );
  }
}

/* ============================== 修改主密码 ============================== */

class _ChangePasswordDialog extends StatefulWidget {
  final AppStore store;
  const _ChangePasswordDialog({required this.store});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_new.text.length < 8) {
      setState(() => _error = '新主密码至少需要 8 位');
      return;
    }
    if (_new.text != _confirm.text) {
      setState(() => _error = '两次输入的新主密码不一致');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 60));
    try {
      await widget.store.vaultChangePassword(_old.text, _new.text);
      if (!mounted) return;
      toast(context, '主密码已修改，全部账号已用新密钥重新加密');
      Navigator.pop(context);
    } on VaultAuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogShell(
      title: '修改主密码',
      subtitle: '会用新主密码重新加密所有账号；旧密码不保留，请牢记新密码。',
      maxWidth: 460,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormFieldWrap(
            '当前主密码',
            TextField(
              controller: _old,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(hintText: '输入现在使用的主密码'),
            ),
          ),
          const SizedBox(height: 14),
          FormFieldWrap(
            '新主密码',
            TextField(
              controller: _new,
              obscureText: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: '至少 8 位'),
            ),
          ),
          const SizedBox(height: 8),
          _StrengthBar(_new.text),
          const SizedBox(height: 14),
          FormFieldWrap(
            '确认新主密码',
            TextField(
              controller: _confirm,
              obscureText: true,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(hintText: '再输入一遍新主密码'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _ErrorBox(_error!),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? '正在重新加密…' : '确认修改'),
        ),
      ],
    );
  }
}

/* ============================== 导出明文 CSV ============================== */

class _ExportCsvDialog extends StatefulWidget {
  final AppStore store;
  const _ExportCsvDialog({required this.store});

  @override
  State<_ExportCsvDialog> createState() => _ExportCsvDialogState();
}

class _ExportCsvDialogState extends State<_ExportCsvDialog> {
  final _pw = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pw.text.isEmpty) {
      setState(() => _error = '请输入主密码');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 60));
    try {
      final res = widget.store.vaultExportCsv(_pw.text);
      final saved = await saveUserBytes(context, widget.store, res.bytes, res.filename);
      if (!mounted) return;
      if (saved == null) {
        setState(() => _busy = false);
        return;
      }
      toast(context, '已导出 ${res.count} 条明文记录：$saved；用完请尽快删除该文件', error: false);
      Navigator.pop(context);
    } on VaultAuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogShell(
      title: '导出明文 CSV',
      subtitle: 'CSV 会把全部账号和密码以明文保存，任何拿到文件的人都能直接看到。',
      maxWidth: 460,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.amberSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.amber),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '仅建议在迁移到别的密码管理器时使用。导出后请妥善保管，导入完成后立即删除明文文件。',
                    style: TextStyle(fontSize: 12.5, color: AppColors.amber, height: 1.55),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FormFieldWrap(
            '再次输入主密码确认',
            TextField(
              controller: _pw,
              obscureText: true,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(hintText: '主密码'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _ErrorBox(_error!),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? '正在导出…' : '导出明文 CSV'),
        ),
      ],
    );
  }
}
