import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../core/util.dart';
import 'file_actions.dart';
import 'theme.dart';
import 'widgets.dart';

class EmergencyScreen extends StatefulWidget {
  final AppStore store;
  const EmergencyScreen({super.key, required this.store});

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _ContactCtl {
  final String id;
  final TextEditingController name;
  final TextEditingController relation;
  final TextEditingController phone;

  _ContactCtl({String? id, String name = '', String relation = '', String phone = ''})
      : id = id ?? uid('c_'),
        name = TextEditingController(text: name),
        relation = TextEditingController(text: relation),
        phone = TextEditingController(text: phone);

  void dispose() {
    name.dispose();
    relation.dispose();
    phone.dispose();
  }
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  late final TextEditingController _name;
  late final TextEditingController _blood;
  late final TextEditingController _allergies;
  late final TextEditingController _conditions;
  late final TextEditingController _medications;
  late final TextEditingController _hospital;
  late final TextEditingController _insurance;
  late final TextEditingController _insuranceNo;
  late final TextEditingController _note;
  final List<_ContactCtl> _contacts = [];
  bool _saving = false;

  AppStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    final e = store.emergency;
    _name = TextEditingController(text: e.name);
    _blood = TextEditingController(text: e.bloodType);
    _allergies = TextEditingController(text: e.allergies);
    _conditions = TextEditingController(text: e.conditions);
    _medications = TextEditingController(text: e.medications);
    _hospital = TextEditingController(text: e.hospital);
    _insurance = TextEditingController(text: e.insurance);
    _insuranceNo = TextEditingController(text: e.insuranceNo);
    _note = TextEditingController(text: e.note);
    for (final c in e.contacts) {
      _contacts.add(_ContactCtl(
        id: c.id,
        name: c.name,
        relation: c.relation,
        phone: c.phone,
      ));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _blood.dispose();
    _allergies.dispose();
    _conditions.dispose();
    _medications.dispose();
    _hospital.dispose();
    _insurance.dispose();
    _insuranceNo.dispose();
    _note.dispose();
    for (final c in _contacts) {
      c.dispose();
    }
    super.dispose();
  }

  EmergencyCard _collect() {
    return EmergencyCard(
      name: _name.text.trim(),
      bloodType: _blood.text.trim(),
      allergies: _allergies.text.trim(),
      conditions: _conditions.text.trim(),
      medications: _medications.text.trim(),
      hospital: _hospital.text.trim(),
      insurance: _insurance.text.trim(),
      insuranceNo: _insuranceNo.text.trim(),
      note: _note.text.trim(),
      contacts: _contacts
          .where((c) => c.name.text.trim().isNotEmpty || c.phone.text.trim().isNotEmpty)
          .map((c) => EmergencyContact(
                id: c.id,
                name: c.name.text.trim(),
                relation: c.relation.text.trim(),
                phone: c.phone.text.trim(),
              ))
          .toList(),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await store.saveEmergency(_collect());
      if (mounted) {
        setState(() => _saving = false);
        toast(context, '应急卡已保存');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, '保存失败：$e', error: true);
      }
    }
  }

  String _plainText() {
    final c = _collect();
    final b = StringBuffer('【应急卡】\n');
    void line(String label, String value) {
      if (value.isNotEmpty) b.writeln('$label：$value');
    }

    line('姓名', c.name);
    line('血型', c.bloodType);
    line('过敏史', c.allergies);
    line('既往病史', c.conditions);
    line('长期用药', c.medications);
    line('常用医院', c.hospital);
    if (c.insurance.isNotEmpty || c.insuranceNo.isNotEmpty) {
      final s = [c.insurance, if (c.insuranceNo.isNotEmpty) '保单号 ${c.insuranceNo}']
          .where((x) => x.isNotEmpty)
          .join(' / ');
      b.writeln('医疗保险：$s');
    }
    if (c.contacts.isNotEmpty) {
      b.writeln('紧急联系人：');
      for (final ct in c.contacts) {
        b.writeln('· ${[ct.relation, ct.name, ct.phone].where((x) => x.isNotEmpty).join(' ')}');
      }
    }
    line('备注', c.note);
    return b.toString().trimRight();
  }

  Future<void> _copyText() async {
    await Clipboard.setData(ClipboardData(text: _plainText()));
    if (mounted) toast(context, '已复制应急卡文字');
  }

  String _buildHtml() {
    final c = _collect();
    String esc(String s) => const HtmlEscape().convert(s);
    String row(String label, String value) => value.isEmpty
        ? ''
        : '<div class="row"><div class="label">${esc(label)}</div><div class="value">${esc(value).replaceAll('\n', '<br>')}</div></div>';
    final contacts = c.contacts.isEmpty
        ? ''
        : '<h2>紧急联系人</h2>${c.contacts.map((ct) => '<div class="row"><div class="label">${esc(ct.relation.isEmpty ? '联系人' : ct.relation)}</div><div class="value"><strong>${esc(ct.name)}</strong>　${esc(ct.phone)}</div></div>').join()}';
    final ins = [c.insurance, if (c.insuranceNo.isNotEmpty) '保单号 ${c.insuranceNo}']
        .where((x) => x.isNotEmpty)
        .join(' / ');
    return '''<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<title>应急卡${c.name.isEmpty ? '' : ' - ${esc(c.name)}'}</title>
<style>
  * { box-sizing: border-box; }
  body { font-family: "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", sans-serif; color: #111827; margin: 0; padding: 28px; background: #fff; }
  .card { max-width: 760px; margin: 0 auto; border: 2px solid #111827; border-radius: 14px; padding: 24px 26px; }
  h1 { font-size: 24px; margin: 0 0 2px; letter-spacing: 2px; }
  .sub { color: #6b7280; font-size: 12px; margin-bottom: 16px; }
  h2 { font-size: 15px; margin: 18px 0 8px; padding-bottom: 5px; border-bottom: 1px solid #d1d5db; }
  .row { display: flex; padding: 7px 0; border-bottom: 1px dashed #e5e7eb; font-size: 14px; }
  .row:last-child { border-bottom: none; }
  .label { width: 104px; flex: none; color: #6b7280; }
  .value { flex: 1; line-height: 1.6; word-break: break-word; }
  .foot { margin-top: 18px; color: #6b7280; font-size: 11px; }
  @media print { body { padding: 0; } .card { border-width: 2px; } }
</style>
</head>
<body>
<div class="card">
  <h1>应急卡</h1>
  <div class="sub">如遇紧急情况，请先查看本卡信息并联系紧急联系人 · 更新于 ${esc(humanTime(DateTime.now()))}</div>
  ${row('姓名', c.name)}
  ${row('血型', c.bloodType)}
  ${row('过敏史', c.allergies)}
  ${row('既往病史', c.conditions)}
  ${row('长期用药', c.medications)}
  ${row('常用医院', c.hospital)}
  ${row('医疗保险', ins)}
  $contacts
  ${row('备注', c.note)}
  <div class="foot">由「证件与材料档案管家」本地生成，未上传任何服务器。</div>
</div>
</body>
</html>''';
  }

  Future<void> _exportHtml() async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(_buildHtml()));
      final name = '应急卡_${stamp()}.html';
      final saved = await saveUserBytes(context, store, bytes, name);
      if (saved == null) return;
      if (!mounted) return;
      toast(context, '已导出：$saved，可用浏览器打开后按 Ctrl+P 打印');
      await openLocalPath(context, saved);
    } catch (e) {
      if (mounted) toast(context, '导出失败：$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 28, 30, 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: '应急卡',
            subtitle: '血型、过敏史、长期用药和紧急联系人。可打印一张放钱包或贴冰箱；注意它保存在本机 db.json 里未加密，不要写银行卡密码之类。',
            actions: [
              OutlinedButton.icon(
                onPressed: _copyText,
                icon: const Icon(Icons.copy_outlined, size: 17),
                label: const Text('复制文本'),
              ),
              OutlinedButton.icon(
                onPressed: _exportHtml,
                icon: const Icon(Icons.print_outlined, size: 17),
                label: const Text('导出可打印卡片'),
              ),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 17),
                label: const Text('保存'),
              ),
            ],
          ),
          LayoutBuilder(builder: (ctx, c) {
            final wide = c.maxWidth >= 980;
            final form = _buildFormCard();
            final contacts = _buildContactsCard();
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: form),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: contacts),
                ],
              );
            }
            return Column(children: [form, const SizedBox(height: 16), contacts]);
          }),
        ],
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label,
      {String? hint, int maxLines = 1}) {
    return FormFieldWrap(
      label,
      TextField(
        controller: ctrl,
        maxLines: maxLines,
        decoration: InputDecoration(hintText: hint),
      ),
    );
  }

  Widget _buildFormCard() {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader('基本信息'),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(_name, '姓名 / 称呼', hint: '例如：王先生'),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _field(_blood, '血型', hint: '例如：A 型 Rh+'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _field(_allergies, '过敏史', hint: '药物、食物过敏（没有可留空）', maxLines: 2),
          const SizedBox(height: 14),
          _field(_conditions, '既往病史', hint: '高血压、糖尿病、心脏病等', maxLines: 2),
          const SizedBox(height: 14),
          _field(_medications, '长期用药', hint: '药名、剂量、服用频次', maxLines: 2),
          const SizedBox(height: 14),
          _field(_hospital, '常用医院', hint: '医院名称、就诊卡号等'),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _field(_insurance, '保险公司 / 医保', hint: '例如：中国人寿')),
              const SizedBox(width: 14),
              Expanded(child: _field(_insuranceNo, '保单号', hint: '选填')),
            ],
          ),
          const SizedBox(height: 14),
          _field(_note, '备注', hint: '希望医生或施救者知道的其他信息', maxLines: 2),
        ],
      ),
    );
  }

  Widget _buildContactsCard() {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            '紧急联系人（${_contacts.length}）',
            trailing: '添加',
            onTrailingTap: () => setState(() => _contacts.add(_ContactCtl())),
          ),
          const SizedBox(height: 6),
          const Text('发生紧急情况时按顺序联系；建议至少填一位家属和一位本地联系人。',
              style: TextStyle(fontSize: 12, color: AppColors.faint, height: 1.5)),
          const SizedBox(height: 12),
          if (_contacts.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFD),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line),
              ),
              child: const Center(
                child: Text('还没有紧急联系人',
                    style: TextStyle(fontSize: 12.5, color: AppColors.faint)),
              ),
            ),
          for (var i = 0; i < _contacts.length; i++) _contactRow(i),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => setState(() => _contacts.add(_ContactCtl())),
            icon: const Icon(Icons.person_add_alt_outlined, size: 17),
            label: const Text('添加联系人'),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.soft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 16, color: AppColors.sub),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '修改后记得点右上角「保存」。打印时用「导出可打印卡片」，在浏览器里按 Ctrl+P 只输出卡片本身。',
                    style: TextStyle(fontSize: 12, color: AppColors.sub, height: 1.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactRow(int i) {
    final c = _contacts[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 4,
                child: TextField(
                  controller: c.name,
                  decoration: const InputDecoration(
                    hintText: '姓名',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: c.relation,
                  decoration: const InputDecoration(
                    hintText: '关系',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setState(() {
                  _contacts.removeAt(i).dispose();
                }),
                icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.red),
                tooltip: '删除联系人',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextField(
              controller: c.phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                hintText: '电话，例如：138-0000-0000',
                prefixIcon: Icon(Icons.phone_outlined, size: 17),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
