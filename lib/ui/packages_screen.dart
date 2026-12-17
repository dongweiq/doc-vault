import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'theme.dart';
import 'widgets.dart';

class PackagesScreen extends StatelessWidget {
  final AppStore store;
  final ValueChanged<String> onOpen;
  const PackagesScreen({super.key, required this.store, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: '材料包',
            subtitle: '入职、驻场、体检、签证…… 把要交的材料列成清单，逐项打勾，一键打包 ZIP。',
            actions: [
              FilledButton.icon(
                onPressed: () => showTemplateDialog(context, store, onOpen),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('从模板新建'),
              ),
            ],
          ),
          if (store.packages.isEmpty)
            EmptyHint(
              icon: Icons.inventory_2_outlined,
              title: '还没有材料包',
              desc: '选一个内置模板开始，或者新建空白材料包自己加项。',
              action: FilledButton.icon(
                onPressed: () => showTemplateDialog(context, store, onOpen),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('从模板新建'),
              ),
            )
          else
            LayoutBuilder(builder: (ctx, c) {
              final cols = c.maxWidth >= 1080
                  ? 3
                  : c.maxWidth >= 700
                      ? 2
                      : 1;
              const gap = 14.0;
              final w = ((c.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final pkg in store.packages)
                    SizedBox(
                      width: w,
                      child: _PackageCard(
                        pkg: pkg,
                        onTap: () => onOpen(pkg.id),
                        onDelete: () => _deletePackage(context, store, pkg),
                      ),
                    ),
                ],
              );
            }),
        ],
      ),
    );
  }

  Future<void> _deletePackage(
      BuildContext context, AppStore store, MaterialPackage pkg) async {
    final ok = await confirmDialog(
      context,
      title: '删除材料包「${pkg.name}」？',
      message: '会同时删除这个材料包里的材料项和单独上传的附件；已导出的 ZIP 不受影响，'
          '已关联的证件库附件也不会被删除。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    await store.deletePackage(pkg);
    if (context.mounted) toast(context, '已删除「${pkg.name}」');
  }
}

class _PackageCard extends StatelessWidget {
  final MaterialPackage pkg;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _PackageCard({required this.pkg, required this.onTap, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final done = pkg.doneCount;
    final total = pkg.items.length;
    final missing = pkg.missingRequired;
    final pct = (pkg.progress * 100).round();
    final dl = pkg.deadline.isEmpty ? null : daysUntil(pkg.deadline);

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
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.amberSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.inventory_2_outlined,
                    size: 19, color: AppColors.amber),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pkg.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink)),
                    if (pkg.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(pkg.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.sub, height: 1.4)),
                    ],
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
                        Text('删除材料包', style: TextStyle(color: AppColors.red, fontSize: 13.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (pkg.deadline.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('截止 ${pkg.deadline}',
                      style: const TextStyle(fontSize: 12, color: AppColors.sub)),
                  if (dl != null)
                    dl < 0
                        ? AppBadge.red('已过 ${-dl} 天')
                        : dl <= 7
                            ? AppBadge.amber('还剩 $dl 天')
                            : AppBadge('还剩 $dl 天'),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(child: Text('已备 $done / $total 项',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.sub))),
              Text('$pct%',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pkg.progress,
              minHeight: 6,
              color: total > 0 && done == total ? AppColors.green : AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          if (total == 0)
            const Text('还没有材料项，点进去添加',
                style: TextStyle(fontSize: 12, color: AppColors.faint))
          else if (missing > 0)
            Text('必交材料还缺 $missing 项',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.red, fontWeight: FontWeight.w500))
          else
            const Text('必交材料已齐',
                style: TextStyle(
                    fontSize: 12, color: AppColors.green, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

/* ============================== 模板选择弹窗 ============================== */

Future<void> showTemplateDialog(
    BuildContext context, AppStore store, ValueChanged<String> onOpen) async {
  final tpl = await showDialog<PkgTemplate?>(
    context: context,
    builder: (ctx) => DialogShell(
      title: '从模板新建材料包',
      subtitle: '选一个内置清单，创建后还可以随意增删材料项。',
      maxWidth: 640,
      body: Column(
        children: [
          for (final t in kTemplates)
            _TemplateTile(
              name: t.name,
              desc: t.desc,
              count: t.items.length,
              onTap: () => Navigator.pop(ctx, t),
            ),
          _TemplateTile(
            name: '空白材料包',
            desc: '从零开始，自己添加材料项',
            count: 0,
            blank: true,
            onTap: () => Navigator.pop(ctx, const PkgTemplate('', '', [])),
          ),
        ],
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
      ],
    ),
  );
  if (tpl == null) return;
  if (!context.mounted) return;

  String name = tpl.name;
  String desc = tpl.desc;
  if (name.isEmpty) {
    final input = await textInputDialog(context,
        title: '给材料包起个名字',
        hint: '例如：2026 年职称评审材料',
        confirmText: '创建');
    if (input == null || input.trim().isEmpty) return;
    name = input.trim();
    desc = '';
  }
  final pkg = store.newPackageFromTemplate(tpl.items.isEmpty ? null : tpl);
  pkg
    ..name = name
    ..description = desc;
  await store.addPackage(pkg);
  if (context.mounted) toast(context, '已创建「$name」');
  onOpen(pkg.id);
}

class _TemplateTile extends StatelessWidget {
  final String name;
  final String desc;
  final int count;
  final bool blank;
  final VoidCallback onTap;

  const _TemplateTile({
    required this.name,
    required this.desc,
    required this.count,
    this.blank = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFD),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: blank ? AppColors.soft : AppColors.amberSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(blank ? Icons.note_add_outlined : Icons.inventory_2_outlined,
                  size: 19, color: blank ? AppColors.sub : AppColors.amber),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Text(desc, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
                ],
              ),
            ),
            if (count > 0)
              AppBadge('$count 项'),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 20, color: AppColors.faint),
          ],
        ),
      ),
    );
  }
}
