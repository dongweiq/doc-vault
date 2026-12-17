import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'theme.dart';
import 'widgets.dart';

const kRemCats = ['还款', '保险', '证件', '车辆', '医疗体检', '家庭生活', '工作', '其他'];

const _repeatOptions = [
  ('none', '不循环'),
  ('weekly', '每周'),
  ('monthly', '每月'),
  ('yearly', '每年'),
];

class RemindersScreen extends StatefulWidget {
  final AppStore store;
  const RemindersScreen({super.key, required this.store});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  String _cat = '全部';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final list = store.reminders.where((r) {
      if (_cat != '全部' && r.category != _cat) return false;
      return true;
    }).toList()
      ..sort((a, b) => a.nextDate.compareTo(b.nextDate));

    final overdue = list.where((r) => daysUntil(r.nextDate) < 0).length;
    final soon = list
        .where((r) {
          final d = daysUntil(r.nextDate);
          return d >= 0 && d <= 7;
        })
        .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: '提醒事项',
            subtitle: '还款、保险续费、车险、年检、体检、换证…… 忘了会误事的事放这里，循环事项完成后自动推进到下一期。',
            actions: [
              FilledButton.icon(
                onPressed: () => showReminderDialog(context, store),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增提醒'),
              ),
            ],
          ),
          if (store.reminders.isNotEmpty) ...[
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _MiniStat('共 ${store.reminders.length} 条提醒', Icons.notifications_none_outlined,
                    AppColors.primary, AppColors.primarySoft),
                if (overdue > 0)
                  _MiniStat('$overdue 条已逾期', Icons.error_outline, AppColors.red,
                      AppColors.redSoft),
                if (soon > 0)
                  _MiniStat('$soon 条 7 天内到期', Icons.schedule, AppColors.amber,
                      AppColors.amberSoft),
              ],
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in ['全部', ...kRemCats])
                      ChoiceChip(
                        label: Text(c),
                        selected: _cat == c,
                        onSelected: (_) => setState(() => _cat = c),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (store.reminders.isEmpty)
            EmptyHint(
              icon: Icons.notifications_none_outlined,
              title: '还没有提醒事项',
              desc: '把容易忘的固定支出、年检、续保、体检都记下来。',
              action: FilledButton.icon(
                onPressed: () => showReminderDialog(context, store),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增第一条提醒'),
              ),
            )
          else if (list.isEmpty)
            const EmptyHint(
              icon: Icons.filter_alt_off_outlined,
              title: '这个类别下没有提醒',
              desc: '换一个类别看看。',
            )
          else
            Column(
              children: [
                for (final r in list)
                  _ReminderCard(
                    reminder: r,
                    store: store,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color fg;
  final Color bg;
  const _MiniStat(this.text, this.icon, this.fg, this.bg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
        ],
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final Reminder reminder;
  final AppStore store;
  const _ReminderCard({required this.reminder, required this.store});

  @override
  Widget build(BuildContext context) {
    final dl = daysUntil(reminder.nextDate);
    final bool overdue = dl < 0;
    final bool soon = dl >= 0 && dl <= 7;
    final fg = overdue ? AppColors.red : (soon ? AppColors.amber : AppColors.primary);
    final bg = overdue ? AppColors.redSoft : (soon ? AppColors.amberSoft : AppColors.primarySoft);
    final date = parseDateOnly(reminder.nextDate) ?? DateTime.now();
    final statusText = overdue
        ? '已逾期 ${-dl} 天'
        : dl == 0
            ? '就是今天'
            : '还有 $dl 天';
    final isRepeat = reminder.repeat != 'none' && reminder.repeat.isNotEmpty;

    final dateBox = Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        children: [
          Text('${date.month} 月',
              style: TextStyle(fontSize: 11.5, color: fg, fontWeight: FontWeight.w500)),
          Text('${date.day}',
              style: TextStyle(
                  fontSize: 21, height: 1.15, fontWeight: FontWeight.w700, color: fg)),
          Text('${date.year}',
              style: TextStyle(fontSize: 10.5, color: fg.withOpacity(0.8))),
        ],
      ),
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(reminder.title,
                style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink)),
            AppBadge(reminder.category),
            if (isRepeat)
              AppBadge('${repeatLabel(reminder.repeat)}循环',
                  fg: AppColors.purple, bg: AppColors.purpleSoft),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Icon(Icons.schedule, size: 13, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text('${reminder.nextDate} · $statusText',
                  style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
        if (reminder.note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(reminder.note,
              style: const TextStyle(fontSize: 12, color: AppColors.sub, height: 1.45)),
        ],
      ],
    );

    final completeBtn = OutlinedButton(
      onPressed: () => _complete(context),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        foregroundColor: AppColors.green,
        side: const BorderSide(color: Color(0xFFBFE3D3)),
        minimumSize: const Size(0, 36),
      ),
      child: Text(isRepeat ? '完成本次' : '已完成'),
    );
    final editBtn = IconButton(
      onPressed: () => showReminderDialog(context, store, reminder: reminder),
      icon: const Icon(Icons.edit_outlined, size: 19),
      tooltip: '编辑',
    );
    final deleteBtn = IconButton(
      onPressed: () => _delete(context),
      icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.red),
      tooltip: '删除',
    );

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: LayoutBuilder(builder: (context, c) {
        // 手机竖屏（卡片宽度较小）：操作按钮换到第二行，避免挤压标题和日期
        if (c.maxWidth < 500) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  dateBox,
                  const SizedBox(width: 14),
                  Expanded(child: info),
                  const SizedBox(width: 6),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [completeBtn, editBtn, deleteBtn],
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            dateBox,
            const SizedBox(width: 14),
            Expanded(child: info),
            const SizedBox(width: 8),
            completeBtn,
            editBtn,
            deleteBtn,
          ],
        );
      }),
    );
  }

  Future<void> _complete(BuildContext context) async {
    final isRepeat = reminder.repeat != 'none' && reminder.repeat.isNotEmpty;
    if (!isRepeat) {
      final ok = await confirmDialog(
        context,
        title: '标记「${reminder.title}」为已完成？',
        message: '这是不循环的提醒，完成后会从列表中移除。',
        confirmText: '完成并移除',
      );
      if (!ok) return;
    }
    await store.completeReminder(reminder);
    if (!context.mounted) return;
    if (isRepeat) {
      toast(context, '已完成本次，下次提醒：${reminder.nextDate}');
    } else {
      toast(context, '已完成「${reminder.title}」');
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: '删除提醒「${reminder.title}」？',
      message: '删除后不会再出现在总览的近期提醒里。',
      confirmText: '删除',
      danger: true,
    );
    if (!ok) return;
    await store.deleteReminder(reminder.id);
    if (context.mounted) toast(context, '已删除提醒');
  }
}

/* ============================== 提醒编辑弹窗 ============================== */

Future<void> showReminderDialog(BuildContext context, AppStore store,
    {Reminder? reminder}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReminderDialog(store: store, reminder: reminder),
  );
}

class _ReminderDialog extends StatefulWidget {
  final AppStore store;
  final Reminder? reminder;
  const _ReminderDialog({required this.store, this.reminder});

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late String _category;
  late String _repeat;
  late String _date;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.reminder == null;

  @override
  void initState() {
    super.initState();
    final r = widget.reminder;
    _title = TextEditingController(text: r?.title ?? '');
    _note = TextEditingController(text: r?.note ?? '');
    _category = r?.category ?? '还款';
    if (!kRemCats.contains(_category)) _category = '其他';
    _repeat = r?.repeat ?? 'none';
    if (!_repeatOptions.any((e) => e.$1 == _repeat)) _repeat = 'none';
    _date = r?.nextDate ?? fmtDate(DateTime.now().add(const Duration(days: 7)));
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDateOnly(_date) ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
      helpText: '选择提醒日期',
    );
    if (picked != null) setState(() => _date = fmtDate(picked));
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = '请填写提醒标题');
      return;
    }
    if (parseDateOnly(_date) == null) {
      setState(() => _error = '请选择提醒日期');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final r = widget.reminder ?? Reminder(id: uid('r_'), title: '', nextDate: _date);
      r
        ..title = _title.text.trim()
        ..category = _category
        ..nextDate = _date
        ..repeat = _repeat
        ..note = _note.text.trim();
      if (_isNew) {
        await widget.store.addReminder(r);
      } else {
        await widget.store.updateReminder(r);
      }
      if (!mounted) return;
      toast(context, _isNew ? '已添加提醒「${r.title}」' : '已保存提醒');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogShell(
      title: _isNew ? '新增提醒' : '编辑提醒',
      maxWidth: 520,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormFieldWrap(
            '提醒标题',
            TextField(
              controller: _title,
              autofocus: _isNew,
              decoration: const InputDecoration(hintText: '例如：车险续费 / 房贷还款 / 年度体检'),
            ),
            required: true,
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FormFieldWrap(
                  '提醒日期',
                  InkWell(
                    onTap: _pickDate,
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
                          const Icon(Icons.calendar_today_outlined,
                              size: 16, color: AppColors.sub),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_date,
                                style: const TextStyle(fontSize: 13.5, color: AppColors.ink)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FormFieldWrap(
                  '循环',
                  DropdownButtonFormField<String>(
                    value: _repeat,
                    isExpanded: true,
                    items: [
                      for (final (v, label) in _repeatOptions)
                        DropdownMenuItem(value: v, child: Text(label)),
                    ],
                    onChanged: (v) => setState(() => _repeat = v ?? 'none'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FormFieldWrap(
            '类别',
            DropdownButtonFormField<String>(
              value: _category,
              isExpanded: true,
              items: [
                for (final c in kRemCats) DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v ?? '其他'),
            ),
          ),
          const SizedBox(height: 14),
          FormFieldWrap(
            '备注',
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(hintText: '金额、尾号、经办渠道等（选填）'),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '循环提醒点「完成本次」后，会从原日期自动推进到下一个还没到的日期（例如每月 25 日还款）。',
            style: TextStyle(fontSize: 12, color: AppColors.faint, height: 1.55),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.red)),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_isNew ? '保存提醒' : '保存修改'),
        ),
      ],
    );
  }
}
