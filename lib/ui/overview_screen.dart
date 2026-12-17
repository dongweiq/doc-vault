import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'documents_screen.dart';
import 'packages_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class OverviewScreen extends StatelessWidget {
  final AppStore store;
  final ValueChanged<int> onNavigate;
  final ValueChanged<String> onOpenPackage;

  const OverviewScreen({
    super.key,
    required this.store,
    required this.onNavigate,
    required this.onOpenPackage,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final warnDays = store.settings.warnDays;
    final expiring = store.expiringDocs;
    final expired = store.expiredDocs;
    final attention = [...expired, ...expiring];
    final unfinished =
        store.packages.where((p) => p.missingRequired > 0 || p.items.isEmpty).length;
    final reminders = [...store.reminders]
      ..sort((a, b) => a.nextDate.compareTo(b.nextDate));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: '${greetingByHour()}，今天也从容一点',
            subtitle:
                '${now.year}年${now.month}月${now.day}日 ${weekdayCn(now)} · 证件、有效期和待办材料，一眼看清。',
            actions: [
              OutlinedButton.icon(
                onPressed: () => showTemplateDialog(context, store, onOpenPackage),
                icon: const Icon(Icons.inventory_2_outlined, size: 17),
                label: const Text('新建材料包'),
              ),
              FilledButton.icon(
                onPressed: () => showDocumentDialog(context, store),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增证件'),
              ),
            ],
          ),

          /* 统计卡片 */
          LayoutBuilder(builder: (ctx, c) {
            final cols = c.maxWidth >= 1000
                ? 4
                : c.maxWidth >= 620
                    ? 2
                    : 1;
            const gap = 14.0;
            final w = ((c.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
            final cards = [
              _StatCard(
                icon: Icons.badge_outlined,
                label: '在库证件',
                value: '${store.documents.length}',
                unit: '件',
                fg: AppColors.primary,
                bg: AppColors.primarySoft,
                onTap: () => onNavigate(1),
              ),
              _StatCard(
                icon: Icons.schedule,
                label: '$warnDays 天内到期',
                value: '${expiring.length}',
                unit: '件',
                fg: AppColors.amber,
                bg: AppColors.amberSoft,
                onTap: () => onNavigate(1),
              ),
              _StatCard(
                icon: Icons.error_outline,
                label: '已过期',
                value: '${expired.length}',
                unit: '件',
                fg: AppColors.red,
                bg: AppColors.redSoft,
                onTap: () => onNavigate(1),
              ),
              _StatCard(
                icon: Icons.inventory_2_outlined,
                label: '材料包',
                value: '${store.packages.length}',
                unit: unfinished > 0 ? '$unfinished 个未备齐' : '都已备齐',
                fg: AppColors.green,
                bg: AppColors.greenSoft,
                onTap: () => onNavigate(2),
              ),
            ];
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final card in cards) SizedBox(width: w, child: card),
              ],
            );
          }),
          const SizedBox(height: 16),

          LayoutBuilder(builder: (ctx, c) {
            final wide = c.maxWidth >= 900;
            final left = _expirySection(context, attention, warnDays);
            final right = _packagesSection(context, unfinished);
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 16),
                  Expanded(child: right),
                ],
              );
            }
            return Column(children: [left, const SizedBox(height: 16), right]);
          }),
          const SizedBox(height: 16),

          /* 近期提醒 */
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  '近期提醒事项',
                  trailing: '管理提醒',
                  onTrailingTap: () => onNavigate(4),
                ),
                const SizedBox(height: 10),
                if (reminders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_none_outlined,
                            size: 20, color: AppColors.faint),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text('还没有提醒事项。把车险续费、房贷还款、年度体检记在这里，就不会忘。',
                              style: TextStyle(fontSize: 13, color: AppColors.sub)),
                        ),
                        TextButton(
                          onPressed: () => onNavigate(4),
                          child: const Text('去添加'),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: [
                      for (final r in reminders.take(5))
                        _ReminderRow(reminder: r, onTap: () => onNavigate(4)),
                      if (reminders.length > 5)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () => onNavigate(4),
                              child: Text('查看全部 ${reminders.length} 条提醒'),
                            ),
                          ),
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

  Widget _expirySection(
      BuildContext context, List<DocItem> attention, int warnDays) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            '到期提醒',
            trailing: '查看全部证件',
            onTrailingTap: () => onNavigate(1),
          ),
          const SizedBox(height: 10),
          if (store.documents.isEmpty)
            _softHint(
              icon: Icons.badge_outlined,
              text: '还没有登记证件。把身份证、驾驶证、保单等加进来，到期前会在这里提醒。',
            )
          else if (attention.isEmpty)
            _softHint(
              icon: Icons.verified_outlined,
              color: AppColors.green,
              text: '所有证件都在有效期内，$warnDays 天内没有即将到期的。',
            )
          else
            Column(
              children: [
                for (final d in attention.take(5))
                  InkWell(
                    onTap: () => showDocumentDialog(context, store, doc: d),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.ink)),
                                const SizedBox(height: 2),
                                Text(
                                  '${d.category} · 到期日 ${d.expiryDate}',
                                  style: const TextStyle(
                                      fontSize: 12, color: AppColors.sub),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          docExpiryBadge(d, warnDays),
                        ],
                      ),
                    ),
                  ),
                if (attention.length > 5)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => onNavigate(1),
                        child: Text('还有 ${attention.length - 5} 件，查看全部'),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _packagesSection(BuildContext context, int unfinished) {
    final pkgs = [...store.packages]
      ..sort((a, b) {
        final aDone = a.progress >= 1 && a.items.isNotEmpty ? 1 : 0;
        final bDone = b.progress >= 1 && b.items.isNotEmpty ? 1 : 0;
        if (aDone != bDone) return aDone - bDone;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            '材料包进度',
            trailing: '管理材料包',
            onTrailingTap: () => onNavigate(2),
          ),
          const SizedBox(height: 10),
          if (pkgs.isEmpty)
            _softHint(
              icon: Icons.inventory_2_outlined,
              text: '还没有材料包。入职、驻场、体检、签证都有现成模板，一键生成清单。',
            )
          else
            Column(
              children: [
                for (final pkg in pkgs.take(4))
                  InkWell(
                    onTap: () => onOpenPackage(pkg.id),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(pkg.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.ink)),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${pkg.doneCount}/${pkg.items.length}',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.sub),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: pkg.progress,
                              minHeight: 5,
                              color: pkg.items.isNotEmpty && pkg.doneCount == pkg.items.length
                                  ? AppColors.green
                                  : AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Text(
                                pkg.deadline.isEmpty ? '未设截止日期' : '截止 ${pkg.deadline}',
                                style: const TextStyle(
                                    fontSize: 11.5, color: AppColors.faint),
                              ),
                              const Spacer(),
                              if (pkg.missingRequired > 0)
                                Text('必交还缺 ${pkg.missingRequired} 项',
                                    style: const TextStyle(
                                        fontSize: 11.5, color: AppColors.red))
                              else if (pkg.items.isNotEmpty)
                                const Text('必交已齐',
                                    style: TextStyle(
                                        fontSize: 11.5, color: AppColors.green)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (pkgs.length > 4)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => onNavigate(2),
                        child: Text('还有 ${pkgs.length - 4} 个材料包'),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _softHint({
    required IconData icon,
    required String text,
    Color color = AppColors.sub,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color == AppColors.sub ? AppColors.faint : color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 12.5, color: AppColors.sub, height: 1.55)),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color fg;
  final Color bg;
  final VoidCallback onTap;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.fg,
    required this.bg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 21, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.sub, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(value,
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                            height: 1.15)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(unit,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.sub)),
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

class _ReminderRow extends StatelessWidget {
  final Reminder reminder;
  final VoidCallback onTap;

  const _ReminderRow({required this.reminder, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dl = daysUntil(reminder.nextDate);
    final overdue = dl < 0;
    final soon = dl >= 0 && dl <= 7;
    final fg = overdue ? AppColors.red : (soon ? AppColors.amber : AppColors.sub);
    final d = parseDateOnly(reminder.nextDate) ?? DateTime.now();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 40,
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                color: overdue
                    ? AppColors.redSoft
                    : (soon ? AppColors.amberSoft : AppColors.soft),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Text('${d.month}月',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: fg)),
                  Text('${d.day}',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700, color: fg, height: 1.1)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(reminder.title,
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Text(
                    '${reminder.category}${reminder.repeat == 'none' ? '' : ' · ${repeatLabel(reminder.repeat)}循环'}'
                    '${reminder.note.isEmpty ? '' : ' · ${reminder.note}'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.sub),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              overdue ? '已逾期 ${-dl} 天' : (dl == 0 ? '今天' : '还有 $dl 天'),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
