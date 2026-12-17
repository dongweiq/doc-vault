import 'dart:io';

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'attachment_tile.dart';
import 'file_actions.dart';
import 'theme.dart';
import 'widgets.dart';

const kDocCategories = [
  '身份证件',
  '学历证书',
  '职业资格',
  '房产车辆',
  '保险保单',
  '医疗健康',
  '其他',
];

IconData docCategoryIcon(String c) {
  switch (c) {
    case '身份证件':
      return Icons.badge_outlined;
    case '学历证书':
      return Icons.school_outlined;
    case '职业资格':
      return Icons.workspace_premium_outlined;
    case '房产车辆':
      return Icons.home_work_outlined;
    case '保险保单':
      return Icons.health_and_safety_outlined;
    case '医疗健康':
      return Icons.medical_services_outlined;
    default:
      return Icons.description_outlined;
  }
}

Widget docExpiryBadge(DocItem d, int warnDays) {
  if (d.longTerm) return AppBadge.green('长期有效');
  final left = d.daysLeft ?? 0;
  if (left < 0) return AppBadge.red('已过期 ${-left} 天');
  if (left == 0) return AppBadge.amber('今天到期');
  if (left <= warnDays) return AppBadge.amber('还剩 $left 天');
  return AppBadge.green('有效 · ${left} 天');
}

class DocumentsScreen extends StatefulWidget {
  final AppStore store;
  const DocumentsScreen({super.key, required this.store});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _cat = '全部';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final warnDays = store.settings.warnDays;
    final docs = store.documents.where((d) {
      if (_cat != '全部' && d.category != _cat) return false;
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return d.name.toLowerCase().contains(q) ||
          d.number.toLowerCase().contains(q) ||
          d.issuer.toLowerCase().contains(q) ||
          d.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: '证件库',
            subtitle: '统一登记证件号码、有效期和扫描件；到期前会出现在总览的提醒里。',
            actions: [
              FilledButton.icon(
                onPressed: () => showDocumentDialog(context, store),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增证件'),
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
                    hintText: '搜索名称、号码、发证机关或标签…',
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
                      for (final c in ['全部', ...kDocCategories])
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
          if (store.documents.isEmpty)
            EmptyHint(
              icon: Icons.badge_outlined,
              title: '还没有登记证件',
              desc: '把身份证、学历证、保单等登记进来，到期前自动提醒。',
              action: FilledButton.icon(
                onPressed: () => showDocumentDialog(context, store),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增第一件证件'),
              ),
            )
          else if (docs.isEmpty)
            const EmptyHint(
              icon: Icons.search_off,
              title: '没有匹配的证件',
              desc: '换个关键词或类别试试。',
            )
          else
            LayoutBuilder(builder: (ctx, c) {
              final cols = c.maxWidth >= 1120
                  ? 3
                  : c.maxWidth >= 720
                      ? 2
                      : 1;
              const gap = 14.0;
              final w = ((c.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final d in docs)
                    SizedBox(
                      width: w,
                      child: _DocCard(
                        doc: d,
                        warnDays: warnDays,
                        onTap: () => showDocumentDialog(context, store, doc: d),
                        onDelete: () => _deleteDoc(store, d),
                      ),
                    ),
                ],
              );
            }),
        ],
      ),
    );
  }

  Future<void> _deleteDoc(AppStore store, DocItem d) async {
    final ok = await confirmDialog(
      context,
      title: '删除证件「${d.name}」？',
      message: '会同时删除通过「上传附件」复制到数据目录的扫描件；'
          '「引用原路径」的本地文件不会被动到。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    await store.deleteDocument(d.id);
    if (mounted) toast(context, '已删除「${d.name}」');
  }
}

class _DocCard extends StatelessWidget {
  final DocItem doc;
  final int warnDays;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _DocCard({
    required this.doc,
    required this.warnDays,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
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
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(docCategoryIcon(doc.category),
                    size: 20, color: AppColors.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink)),
                    const SizedBox(height: 3),
                    Text(
                      [doc.category, if (doc.issuer.isNotEmpty) doc.issuer]
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.sub),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '更多',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_horiz, size: 20),
                onSelected: (v) {
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 18, color: AppColors.red),
                        SizedBox(width: 8),
                        Text('删除证件', style: TextStyle(color: AppColors.red, fontSize: 13.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              docExpiryBadge(doc, warnDays),
              if (doc.expiryDate.isNotEmpty)
                Text('有效期至 ${doc.expiryDate}',
                    style: const TextStyle(fontSize: 12, color: AppColors.sub)),
            ],
          ),
          if (doc.number.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(maskNumber(doc.number),
                style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.ink,
                    letterSpacing: 0.4,
                    fontWeight: FontWeight.w500)),
          ],
          if (doc.tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in doc.tags.take(4)) AppBadge('# $t'),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.attach_file, size: 14, color: AppColors.sub),
              const SizedBox(width: 4),
              Text('${doc.files.length} 个附件',
                  style: const TextStyle(fontSize: 12, color: AppColors.sub)),
              const Spacer(),
              if (doc.note.isNotEmpty)
                const Icon(Icons.sticky_note_2_outlined,
                    size: 14, color: AppColors.faint),
            ],
          ),
        ],
      ),
    );
  }
}

/* ============================== 证件编辑弹窗 ============================== */

Future<void> showDocumentDialog(BuildContext context, AppStore store,
    {DocItem? doc}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DocDialog(store: store, doc: doc),
  );
}

class _DocDialog extends StatefulWidget {
  final AppStore store;
  final DocItem? doc;
  const _DocDialog({required this.store, this.doc});

  @override
  State<_DocDialog> createState() => _DocDialogState();
}

class _PendingFile {
  final String path;
  final String name;
  final bool linked;
  _PendingFile(this.path, this.name, this.linked);
}

class _DocDialogState extends State<_DocDialog> {
  late final TextEditingController _name;
  late final TextEditingController _number;
  late final TextEditingController _issuer;
  late final TextEditingController _tags;
  late final TextEditingController _note;
  late String _category;
  late String _issueDate;
  late String _expiryDate;
  late bool _longTerm;
  final List<_PendingFile> _pending = [];
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.doc == null;

  @override
  void initState() {
    super.initState();
    final d = widget.doc;
    _name = TextEditingController(text: d?.name ?? '');
    _number = TextEditingController(text: d?.number ?? '');
    _issuer = TextEditingController(text: d?.issuer ?? '');
    _tags = TextEditingController(text: (d?.tags ?? []).join(', '));
    _note = TextEditingController(text: d?.note ?? '');
    _category = d?.category ?? '身份证件';
    if (!kDocCategories.contains(_category)) _category = '其他';
    _issueDate = d?.issueDate ?? '';
    _expiryDate = d?.expiryDate ?? '';
    _longTerm = d?.longTerm ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _issuer.dispose();
    _tags.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool expiry) async {
    final initial = parseDateOnly(expiry ? _expiryDate : _issueDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100, 12, 31),
      helpText: expiry ? '选择到期日期' : '选择签发日期',
    );
    if (picked == null) return;
    setState(() {
      if (expiry) {
        _expiryDate = fmtDate(picked);
        _longTerm = false;
      } else {
        _issueDate = fmtDate(picked);
      }
    });
  }

  Future<void> _addFiles({required bool copy}) async {
    final link = !copy && !_isAndroid;
    final paths = await pickLocalFiles(multiple: true);
    if (paths.isEmpty || !mounted) return;
    setState(() {
      for (final path in paths) {
        _pending.add(_PendingFile(path, path.split(RegExp(r'[\\/]')).last, link));
      }
    });
  }

  bool get _isAndroid => Theme.of(context).platform == TargetPlatform.android;

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = '请填写证件名称');
      return;
    }
    if (!_longTerm && _expiryDate.isNotEmpty) {
      final e = parseDateOnly(_expiryDate);
      final i = parseDateOnly(_issueDate);
      if (e != null && i != null && e.isBefore(i)) {
        setState(() => _error = '到期日期不能早于签发日期');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final tags = _tags.text
          .split(RegExp(r'[,，、;；]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .take(12)
          .toList();
      final expiry = _longTerm ? '' : _expiryDate;
      final d = widget.doc ?? DocItem(id: uid('d_'), name: '');
      d
        ..name = _name.text.trim()
        ..category = _category
        ..number = _number.text.trim()
        ..issuer = _issuer.text.trim()
        ..issueDate = _issueDate
        ..expiryDate = expiry
        ..tags = tags
        ..note = _note.text.trim();
      if (_isNew) {
        await widget.store.addDocument(d);
      } else {
        await widget.store.updateDocument(d);
      }
      String? warn;
      for (final pf in _pending) {
        try {
          if (pf.linked) {
            await widget.store.linkFileToDoc(d, pf.path, displayName: pf.name);
          } else {
            await widget.store.attachFileToDoc(d, pf.path, displayName: pf.name);
          }
        } catch (e) {
          warn = '$e';
        }
      }
      if (!mounted) return;
      if (warn != null) {
        toast(context, '证件已保存，但部分附件失败：$warn', error: true);
      } else {
        toast(context, _isNew ? '已添加「${d.name}」' : '已保存「${d.name}」');
      }
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _error = '$e';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingFiles = widget.doc?.files ?? const <Attachment>[];
    final totalFiles = existingFiles.length + _pending.length;
    return DialogShell(
      title: _isNew ? '新增证件' : '编辑证件',
      subtitle: _isNew ? '登记后可以随时上传扫描件或引用原文件。' : widget.doc!.name,
      maxWidth: 660,
      body: LayoutBuilder(builder: (ctx, c) {
        final narrow = c.maxWidth < 480;
        Widget pair(Widget a, Widget b) => narrow
            ? Column(children: [a, const SizedBox(height: 14), b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: 14),
                Expanded(child: b),
              ]);
        Widget dateBox(String label, String value, VoidCallback onPick, VoidCallback? onClear) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label.isNotEmpty) FieldLabel(label),
              InkWell(
                onTap: onPick,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 45,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.sub),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          value.isEmpty ? '选择日期' : value,
                          style: TextStyle(
                              fontSize: 13.5,
                              color: value.isEmpty ? AppColors.faint : AppColors.ink),
                        ),
                      ),
                      if (value.isNotEmpty && onClear != null)
                        InkWell(
                          onTap: onClear,
                          child: const Icon(Icons.close, size: 16, color: AppColors.faint),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            pair(
              FormFieldWrap(
                '证件名称',
                TextField(
                  controller: _name,
                  autofocus: _isNew,
                  decoration: const InputDecoration(hintText: '例如：居民身份证 / 驾驶证'),
                ),
                required: true,
              ),
              FormFieldWrap(
                '类别',
                DropdownButtonFormField<String>(
                  value: _category,
                  isExpanded: true,
                  items: [
                    for (final c in kDocCategories)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? '其他'),
                ),
              ),
            ),
            const SizedBox(height: 14),
            pair(
              FormFieldWrap(
                '证件号码',
                TextField(
                  controller: _number,
                  decoration: const InputDecoration(hintText: '可留空，列表中默认打码显示'),
                ),
              ),
              FormFieldWrap(
                '发证机关',
                TextField(
                  controller: _issuer,
                  decoration: const InputDecoration(hintText: '例如：保定市公安局'),
                ),
              ),
            ),
            const SizedBox(height: 14),
            pair(
              dateBox('签发日期', _issueDate, () => _pickDate(false),
                  _issueDate.isEmpty ? null : () => setState(() => _issueDate = '')),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: FieldLabel('有效期至（到期日）')),
                      InkWell(
                        onTap: () => setState(() {
                          _longTerm = !_longTerm;
                          if (_longTerm) _expiryDate = '';
                        }),
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _longTerm
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              size: 18,
                              color: _longTerm ? AppColors.primary : AppColors.faint,
                            ),
                            const SizedBox(width: 4),
                            const Text('长期有效',
                                style: TextStyle(fontSize: 12.5, color: AppColors.sub)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Opacity(
                    opacity: _longTerm ? 0.45 : 1,
                    child: AbsorbPointer(
                      absorbing: _longTerm,
                      child: dateBox('', _expiryDate, () => _pickDate(true),
                          _expiryDate.isEmpty ? null : () => setState(() => _expiryDate = '')),
                    ),
                  ),
                  // 抵消 dateBox 内部自带的标签位置
                  if (_longTerm)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('长期有效证件不会产生到期提醒。',
                          style: TextStyle(fontSize: 11.5, color: AppColors.sub)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FormFieldWrap(
              '标签',
              TextField(
                controller: _tags,
                decoration: const InputDecoration(hintText: '用逗号分隔，例如：常用, 原件在家'),
              ),
            ),
            const SizedBox(height: 14),
            FormFieldWrap(
              '备注',
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: const InputDecoration(hintText: '原件存放位置、用途等（选填）'),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Icon(Icons.attach_file, size: 16, color: AppColors.sub),
                const SizedBox(width: 6),
                Text('附件（$totalFiles）',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('上传=复制进数据目录；引用=只记录原文件路径',
                      style: TextStyle(fontSize: 11.5, color: AppColors.faint),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _addFiles(copy: true),
                  icon: const Icon(Icons.upload_file_outlined, size: 17),
                  label: const Text('上传附件'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _addFiles(copy: false),
                  icon: const Icon(Icons.link_outlined, size: 17),
                  label: Text(_isAndroid ? '选择文件（复制）' : '引用本地文件'),
                ),
              ],
            ),
            if (existingFiles.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final f in existingFiles)
                AttachmentTile(
                  att: f,
                  onOpen: () => openLocalPath(context, f.path),
                  onDelete: () async {
                    await widget.store.deleteDocAttachment(widget.doc!, f);
                    if (mounted) setState(() {});
                  },
                ),
            ],
            if (_pending.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (var i = 0; i < _pending.length; i++)
                _PendingTile(
                  file: _pending[i],
                  onDelete: () => setState(() => _pending.removeAt(i)),
                ),
            ],
            if (totalFiles == 0)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('还没有附件。保存后也可以在编辑界面继续添加。',
                    style: TextStyle(fontSize: 12, color: AppColors.faint)),
              ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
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
                      child: Text(_error!,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.red)),
                    ),
                  ],
                ),
              ),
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
                  width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(_isNew ? '保存证件' : '保存修改'),
        ),
      ],
    );
  }
}

class _PendingTile extends StatelessWidget {
  final _PendingFile file;
  final VoidCallback onDelete;
  const _PendingTile({required this.file, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final size = () {
      try {
        final f = File(file.path);
        return f.existsSync() ? f.lengthSync() : 0;
      } catch (_) {
        return 0;
      }
    }();
    return AttachmentTile(
      att: Attachment(
        id: file.path,
        name: file.name,
        path: file.path,
        linked: file.linked,
        size: size,
      ),
      onOpen: () => openLocalPath(context, file.path),
      onDelete: onDelete,
    );
  }
}
