import 'dart:io';

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'attachment_tile.dart';
import 'file_actions.dart';
import 'theme.dart';
import 'widgets.dart';

class PackageDetailScreen extends StatefulWidget {
  final AppStore store;
  final MaterialPackage pkg;
  final VoidCallback onBack;
  final VoidCallback onDeleted;

  const PackageDetailScreen({
    super.key,
    required this.store,
    required this.pkg,
    required this.onBack,
    required this.onDeleted,
  });

  @override
  State<PackageDetailScreen> createState() => _PackageDetailScreenState();
}

class _PackageDetailScreenState extends State<PackageDetailScreen> {
  final _addCtrl = TextEditingController();
  bool _addRequired = true;
  bool _exporting = false;

  @override
  void dispose() {
    _addCtrl.dispose();
    super.dispose();
  }

  MaterialPackage get pkg => widget.pkg;
  AppStore get store => widget.store;

  Future<void> _setDone(PkgItem it, bool value) async {
    it.done = value;
    await store.savePackage(pkg);
  }

  Future<void> _toggleRequired(PkgItem it) async {
    it.required = !it.required;
    await store.savePackage(pkg);
  }

  Future<void> _addItem() async {
    final t = _addCtrl.text.trim();
    if (t.isEmpty) return;
    await store.addPackageItem(pkg, t, required: _addRequired);
    _addCtrl.clear();
    if (mounted) setState(() {});
  }

  Future<void> _removeItem(PkgItem it) async {
    final ok = await confirmDialog(
      context,
      title: '删除材料项「${it.title}」？',
      message: '会同时移除这一项单独上传的附件；如果它关联了证件，只解除关联，不会删证件库里的内容。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    await store.removePackageItem(pkg, it);
  }

  Future<void> _removeItemFile(PkgItem it, Attachment att) async {
    await store.deletePackageItemAttachment(pkg, it, att);
  }

  Future<void> _addItemFiles(PkgItem it) async {
    final paths = await pickLocalFiles(multiple: true);
    if (paths.isEmpty) return;
    String? warn;
    for (final path in paths) {
      try {
        await store.attachFileToPackageItem(pkg, it, path);
      } catch (e) {
        warn = '$e';
      }
    }
    if (!mounted) return;
    if (warn != null) {
      toast(context, '部分文件添加失败：$warn', error: true);
    } else {
      setState(() {});
    }
  }

  Future<void> _linkDocument(PkgItem it) async {
    final docs = store.documents;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => DialogShell(
        title: '关联证件库中的证件',
        subtitle: '导出材料包时，会自动把该证件名下的全部附件放进这一项的文件夹。',
        maxWidth: 520,
        body: docs.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('证件库里还没有证件，请先到「证件库」登记并上传附件。',
                    style: TextStyle(fontSize: 13.5, color: AppColors.sub)),
              )
            : Column(
                children: [
                  for (final d in docs)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.pop(ctx, d.id),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFD),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: it.documentId == d.id
                                  ? AppColors.primary
                                  : AppColors.line,
                              width: it.documentId == d.id ? 1.4 : 1),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.badge_outlined,
                                size: 19, color: AppColors.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(d.name,
                                      style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.ink)),
                                  const SizedBox(height: 2),
                                  Text('${d.category} · ${d.files.length} 个附件',
                                      style: const TextStyle(
                                          fontSize: 12, color: AppColors.sub)),
                                ],
                              ),
                            ),
                            if (it.documentId == d.id)
                              const Icon(Icons.check_circle,
                                  size: 18, color: AppColors.primary),
                          ],
                        ),
                      ),
                    ),
                  if (it.documentId != null)
                    TextButton.icon(
                      onPressed: () => Navigator.pop(ctx, ''),
                      icon: const Icon(Icons.link_off, size: 17),
                      label: const Text('清除关联'),
                    ),
                ],
              ),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        ],
      ),
    );
    if (picked == null) return;
    it.documentId = picked.isEmpty ? null : picked;
    await store.savePackage(pkg);
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final res = await store.exportPackage(pkg);
      if (!mounted) return;
      setState(() => _exporting = false);
      await _showExportResult(res);
    } catch (e) {
      if (mounted) {
        setState(() => _exporting = false);
        toast(context, '打包失败：$e', error: true);
      }
    }
  }

  Future<void> _showExportResult(ExportResult res) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.greenSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(Icons.check, color: AppColors.green, size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('材料包已打包完成',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink)),
                          SizedBox(height: 2),
                          Text('压缩包已保存到本机数据目录的 exports 文件夹',
                              style: TextStyle(fontSize: 12.5, color: AppColors.sub)),
                        ],
                      ),
                    ),
                    IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, size: 20)),
                  ],
                ),
                const SizedBox(height: 16),
                Text(res.filename,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.ink)),
                const SizedBox(height: 6),
                Text(
                  '共 ${pkg.items.length} 项材料 · ${res.fileCount} 个文件 · ${fmtBytes(res.size)}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.sub),
                ),
                if (res.missing.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amberSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('还有 ${res.missing.length} 项必交材料没备齐：',
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.amber)),
                        const SizedBox(height: 4),
                        Text(res.missing.map((e) => '· $e').join('\n'),
                            style: const TextStyle(
                                fontSize: 12.5, color: AppColors.amber, height: 1.6)),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.soft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: SelectableText(res.path,
                      style: const TextStyle(fontSize: 12, color: AppColors.sub)),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => revealLocalPath(context, res.path),
                      icon: const Icon(Icons.folder_open_outlined, size: 17),
                      label: const Text('打开所在文件夹'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final bytes = File(res.path).readAsBytesSync();
                          final saved = await saveUserBytes(
                              ctx, store, bytes, res.filename);
                          if (saved != null && ctx.mounted) {
                            toast(ctx, '已另存为：$saved');
                          }
                        } catch (e) {
                          if (ctx.mounted) toast(ctx, '另存失败：$e', error: true);
                        }
                      },
                      icon: const Icon(Icons.save_alt_outlined, size: 17),
                      label: const Text('另存为…'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('完成'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deletePackage() async {
    final ok = await confirmDialog(
      context,
      title: '删除材料包「${pkg.name}」？',
      message: '会同时删除这个材料包里的材料项和单独上传的附件；已导出的 ZIP 和关联的证件不受影响。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    await store.deletePackage(pkg);
    if (mounted) widget.onDeleted();
  }

  @override
  Widget build(BuildContext context) {
    final done = pkg.doneCount;
    final total = pkg.items.length;
    final missing = pkg.missingRequired;
    final dl = pkg.deadline.isEmpty ? null : daysUntil(pkg.deadline);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 30, 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(builder: (context, c) {
            final titleBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pkg.name,
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink)),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (pkg.description.isNotEmpty)
                      Text(pkg.description,
                          style: const TextStyle(fontSize: 13, color: AppColors.sub)),
                    if (pkg.deadline.isNotEmpty) ...[
                      Text('截止 ${pkg.deadline}',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.sub)),
                      if (dl != null)
                        dl < 0
                            ? AppBadge.red('已过 ${-dl} 天')
                            : dl <= 7
                                ? AppBadge.amber('还剩 $dl 天')
                                : AppBadge('还剩 $dl 天'),
                    ],
                  ],
                ),
              ],
            );
            final actions = Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await showDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => _PackageInfoDialog(store: store, pkg: pkg),
                    );
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('编辑信息'),
                ),
                FilledButton.icon(
                  onPressed: _exporting ? null : _export,
                  icon: _exporting
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.folder_zip_outlined, size: 18),
                  label: Text(_exporting ? '打包中…' : '一键打包 ZIP'),
                ),
                PopupMenuButton<String>(
                  tooltip: '更多',
                  icon: const Icon(Icons.more_horiz, size: 20),
                  onSelected: (v) {
                    if (v == 'delete') _deletePackage();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 18, color: AppColors.red),
                          SizedBox(width: 8),
                          Text('删除材料包',
                              style: TextStyle(color: AppColors.red, fontSize: 13.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            );
            final back = IconButton(
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back, size: 21),
              tooltip: '返回材料包列表',
            );
            // 手机竖屏：标题占一行，操作按钮换到下一行，避免横向溢出
            if (c.maxWidth < 640) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      back,
                      const SizedBox(width: 2),
                      Expanded(child: titleBlock),
                    ],
                  ),
                  const SizedBox(height: 8),
                  actions,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                back,
                const SizedBox(width: 2),
                Expanded(child: titleBlock),
                const SizedBox(width: 12),
                actions,
              ],
            );
          }),
          const SizedBox(height: 18),
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${(pkg.progress * 100).round()}%',
                          style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary)),
                      const Text('完成度',
                          style: TextStyle(fontSize: 12, color: AppColors.sub)),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: pkg.progress,
                          minHeight: 9,
                          color: total > 0 && done == total
                              ? AppColors.green
                              : AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text('已备 $done / $total 项',
                              style: const TextStyle(
                                  fontSize: 12.5, color: AppColors.sub)),
                          Text(
                            missing > 0 ? '必交材料还缺 $missing 项' : '必交材料已齐',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: missing > 0 ? AppColors.red : AppColors.green),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 14, 0, 8),
            child: Text('材料清单',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink)),
          ),
          if (total == 0)
            const EmptyHint(
              icon: Icons.playlist_add,
              title: '还没有材料项',
              desc: '在下方输入名称添加，或者到材料包列表用模板一键生成清单。',
            ),
          for (var i = 0; i < pkg.items.length; i++) _buildItemCard(pkg.items[i], i),
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _addCtrl,
                    onSubmitted: (_) => _addItem(),
                    decoration: const InputDecoration(
                      hintText: '新增材料项，例如：社保缴费记录',
                      prefixIcon: Icon(Icons.add_task_outlined, size: 19),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: () => setState(() => _addRequired = !_addRequired),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          _addRequired ? Icons.check_box : Icons.check_box_outline_blank,
                          size: 19,
                          color: _addRequired ? AppColors.primary : AppColors.faint,
                        ),
                        const SizedBox(width: 4),
                        const Text('必交', style: TextStyle(fontSize: 13, color: AppColors.sub)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _addItem,
                  icon: const Icon(Icons.add, size: 17),
                  label: const Text('添加'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard(PkgItem it, int index) {
    final doc = store.findDocument(it.documentId);
    final linkedFileCount = doc?.files.length ?? 0;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 0),
                child: Checkbox(
                  value: it.done,
                  onChanged: (v) => _setDone(it, v ?? false),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.title,
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: it.done ? AppColors.sub : AppColors.ink)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            onTap: () => _toggleRequired(it),
                            borderRadius: BorderRadius.circular(6),
                            child: Tooltip(
                              message: '点击切换必交 / 选交',
                              child: it.required
                                  ? AppBadge.red('必交')
                                  : AppBadge('选交'),
                            ),
                          ),
                          if (doc != null)
                            Container(
                              padding: const EdgeInsets.only(left: 8, right: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.link, size: 13, color: AppColors.primary),
                                  const SizedBox(width: 4),
                                  Text(
                                    '关联：${doc.name}（$linkedFileCount 个附件）',
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary),
                                  ),
                                  InkWell(
                                    onTap: () async {
                                      it.documentId = null;
                                      await store.savePackage(pkg);
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Icon(Icons.close,
                                          size: 14, color: AppColors.primary),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '更多',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_horiz, size: 20),
                onSelected: (v) {
                  if (v == 'delete') _removeItem(it);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 18, color: AppColors.red),
                        SizedBox(width: 8),
                        Text('删除这一项',
                            style: TextStyle(color: AppColors.red, fontSize: 13.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 44, right: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (it.files.isNotEmpty) const SizedBox(height: 4),
                for (final f in it.files)
                  AttachmentTile(
                    att: f,
                    onOpen: () => openLocalPath(context, f.path),
                    onDelete: () => _removeItemFile(it, f),
                  ),
                if (doc != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      linkedFileCount == 0
                          ? '该证件在证件库里还没有附件，导出时只会带上这一项自己上传的文件。'
                          : '导出时会自动把《${doc.name}》名下的 $linkedFileCount 个附件也放进这一项的文件夹。',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.faint, height: 1.5),
                    ),
                  ),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _linkDocument(it),
                      icon: const Icon(Icons.link_outlined, size: 17),
                      label: Text(doc == null ? '关联证件' : '更换关联'),
                    ),
                    const SizedBox(width: 4),
                    TextButton.icon(
                      onPressed: () => _addItemFiles(it),
                      icon: const Icon(Icons.upload_file_outlined, size: 17),
                      label: const Text('添加附件'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* ============================== 编辑材料包信息 ============================== */

class _PackageInfoDialog extends StatefulWidget {
  final AppStore store;
  final MaterialPackage pkg;
  const _PackageInfoDialog({required this.store, required this.pkg});

  @override
  State<_PackageInfoDialog> createState() => _PackageInfoDialogState();
}

class _PackageInfoDialogState extends State<_PackageInfoDialog> {
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late final TextEditingController _deadline;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.pkg.name);
    _desc = TextEditingController(text: widget.pkg.description);
    _deadline = TextEditingController(text: widget.pkg.deadline);
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _deadline.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDateOnly(_deadline.text) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
      helpText: '选择截止日期',
    );
    if (picked != null) {
      setState(() => _deadline.text = fmtDate(picked));
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = '请填写材料包名称');
      return;
    }
    final dl = _deadline.text.trim();
    if (dl.isNotEmpty && parseDateOnly(dl) == null) {
      setState(() => _error = '截止日期格式应为 yyyy-MM-dd');
      return;
    }
    widget.pkg
      ..name = _name.text.trim()
      ..description = _desc.text.trim()
      ..deadline = dl;
    await widget.store.savePackage(widget.pkg);
    if (!mounted) return;
    toast(context, '已保存材料包信息');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return DialogShell(
      title: '编辑材料包信息',
      maxWidth: 480,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormFieldWrap(
            '名称',
            TextField(controller: _name, autofocus: true),
            required: true,
          ),
          const SizedBox(height: 14),
          FormFieldWrap(
            '说明',
            TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(hintText: '这份材料包是做什么用的（选填）'),
            ),
          ),
          const SizedBox(height: 14),
          FormFieldWrap(
            '截止日期',
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _deadline,
                    decoration: const InputDecoration(hintText: 'yyyy-MM-dd，例如 2026-12-31'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _pickDeadline,
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: const Text('选择'),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: const TextStyle(fontSize: 12.5, color: AppColors.red)),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(onPressed: _save, child: const Text('保存')),
      ],
    );
  }
}
