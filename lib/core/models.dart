import 'util.dart';

List<String> _strList(dynamic v) {
  if (v is List) return v.map((e) => e.toString()).toList();
  return <String>[];
}

class Attachment {
  String id;
  String name;
  String path;
  bool linked;
  int size;
  String addedAt;

  Attachment({
    required this.id,
    required this.name,
    required this.path,
    this.linked = false,
    this.size = 0,
    String? addedAt,
  }) : addedAt = addedAt ?? nowISO();

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '文件').toString(),
        path: (j['path'] ?? '').toString(),
        linked: j['linked'] == true,
        size: (j['size'] as num?)?.toInt() ?? 0,
        addedAt: (j['addedAt'] ?? nowISO()).toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'path': path,
        'linked': linked,
        'size': size,
        'addedAt': addedAt,
      };
}

class DocItem {
  String id;
  String name;
  String category;
  String number;
  String issuer;
  String issueDate;
  String expiryDate;
  List<String> tags;
  String note;
  List<Attachment> files;
  String createdAt;
  String updatedAt;

  DocItem({
    required this.id,
    required this.name,
    this.category = '其他',
    this.number = '',
    this.issuer = '',
    this.issueDate = '',
    this.expiryDate = '',
    List<String>? tags,
    this.note = '',
    List<Attachment>? files,
    String? createdAt,
    String? updatedAt,
  })  : tags = tags ?? [],
        files = files ?? [],
        createdAt = createdAt ?? nowISO(),
        updatedAt = updatedAt ?? nowISO();

  factory DocItem.fromJson(Map<String, dynamic> j) => DocItem(
        id: (j['id'] ?? uid('d_')).toString(),
        name: (j['name'] ?? '未命名证件').toString(),
        category: (j['category'] ?? '其他').toString(),
        number: (j['number'] ?? '').toString(),
        issuer: (j['issuer'] ?? '').toString(),
        issueDate: (j['issueDate'] ?? '').toString(),
        expiryDate: (j['expiryDate'] ?? '').toString(),
        tags: _strList(j['tags']),
        note: (j['note'] ?? '').toString(),
        files: ((j['files'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Attachment.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        createdAt: (j['createdAt'] ?? nowISO()).toString(),
        updatedAt: (j['updatedAt'] ?? nowISO()).toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'number': number,
        'issuer': issuer,
        'issueDate': issueDate,
        'expiryDate': expiryDate,
        'tags': tags,
        'note': note,
        'files': files.map((f) => f.toJson()).toList(),
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  bool get longTerm => expiryDate.isEmpty;
  int? get daysLeft => longTerm ? null : daysUntil(expiryDate);
}

class PkgItem {
  String id;
  String title;
  bool required;
  bool done;
  String? documentId;
  List<Attachment> files;
  String addedAt;

  PkgItem({
    required this.id,
    required this.title,
    this.required = true,
    this.done = false,
    this.documentId,
    List<Attachment>? files,
    String? addedAt,
  })  : files = files ?? [],
        addedAt = addedAt ?? nowISO();

  factory PkgItem.fromJson(Map<String, dynamic> j, {List<Attachment>? oldFiles}) =>
      PkgItem(
        id: (j['id'] ?? uid('i_')).toString(),
        title: (j['title'] ?? '未命名材料').toString(),
        required: j['required'] != false,
        done: j['done'] == true,
        documentId: j['documentId']?.toString(),
        files: oldFiles ??
            ((j['files'] as List?) ?? [])
                .whereType<Map>()
                .map((e) => Attachment.fromJson(Map<String, dynamic>.from(e)))
                .toList(),
        addedAt: (j['addedAt'] ?? nowISO()).toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'required': required,
        'done': done,
        'documentId': documentId,
        'files': files.map((f) => f.toJson()).toList(),
      };
}

class MaterialPackage {
  String id;
  String name;
  String description;
  String deadline;
  List<PkgItem> items;
  String createdAt;
  String updatedAt;

  MaterialPackage({
    required this.id,
    required this.name,
    this.description = '',
    this.deadline = '',
    List<PkgItem>? items,
    String? createdAt,
    String? updatedAt,
  })  : items = items ?? [],
        createdAt = createdAt ?? nowISO(),
        updatedAt = updatedAt ?? nowISO();

  factory MaterialPackage.fromJson(Map<String, dynamic> j) => MaterialPackage(
        id: (j['id'] ?? uid('p_')).toString(),
        name: (j['name'] ?? '未命名材料包').toString(),
        description: (j['description'] ?? '').toString(),
        deadline: (j['deadline'] ?? '').toString(),
        items: ((j['items'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => PkgItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        createdAt: (j['createdAt'] ?? nowISO()).toString(),
        updatedAt: (j['updatedAt'] ?? nowISO()).toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'deadline': deadline,
        'items': items.map((i) => i.toJson()).toList(),
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  int get doneCount => items.where((i) => i.done).length;
  double get progress => items.isEmpty ? 0 : doneCount / items.length;
  int get missingRequired =>
      items.where((i) => i.required && !i.done).length;
}

class Reminder {
  String id;
  String title;
  String category;
  String nextDate;
  String repeat;
  String note;
  String createdAt;
  String updatedAt;

  Reminder({
    required this.id,
    required this.title,
    this.category = '其他',
    required this.nextDate,
    this.repeat = 'none',
    this.note = '',
    String? createdAt,
    String? updatedAt,
  })  : createdAt = createdAt ?? nowISO(),
        updatedAt = updatedAt ?? nowISO();

  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
        id: (j['id'] ?? uid('r_')).toString(),
        title: (j['title'] ?? '提醒').toString(),
        category: (j['category'] ?? '其他').toString(),
        nextDate: (j['nextDate'] ?? '').toString(),
        repeat: (j['repeat'] ?? 'none').toString(),
        note: (j['note'] ?? '').toString(),
        createdAt: (j['createdAt'] ?? nowISO()).toString(),
        updatedAt: (j['updatedAt'] ?? nowISO()).toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'nextDate': nextDate,
        'repeat': repeat,
        'note': note,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };
}

class EmergencyContact {
  String id;
  String name;
  String relation;
  String phone;

  EmergencyContact({
    required this.id,
    this.name = '',
    this.relation = '',
    this.phone = '',
  });

  factory EmergencyContact.fromJson(Map<String, dynamic> j) => EmergencyContact(
        id: (j['id'] ?? uid('c_')).toString(),
        name: (j['name'] ?? '').toString(),
        relation: (j['relation'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'phone': phone,
      };
}

class EmergencyCard {
  String name;
  String bloodType;
  String allergies;
  String conditions;
  String medications;
  String hospital;
  String insurance;
  String insuranceNo;
  String note;
  List<EmergencyContact> contacts;
  String updatedAt;

  EmergencyCard({
    this.name = '',
    this.bloodType = '',
    this.allergies = '',
    this.conditions = '',
    this.medications = '',
    this.hospital = '',
    this.insurance = '',
    this.insuranceNo = '',
    this.note = '',
    List<EmergencyContact>? contacts,
    this.updatedAt = '',
  }) : contacts = contacts ?? [];

  factory EmergencyCard.fromJson(Map<String, dynamic> j) => EmergencyCard(
        name: (j['name'] ?? '').toString(),
        bloodType: (j['bloodType'] ?? '').toString(),
        allergies: (j['allergies'] ?? '').toString(),
        conditions: (j['conditions'] ?? '').toString(),
        medications: (j['medications'] ?? '').toString(),
        hospital: (j['hospital'] ?? '').toString(),
        insurance: (j['insurance'] ?? '').toString(),
        insuranceNo: (j['insuranceNo'] ?? '').toString(),
        note: (j['note'] ?? '').toString(),
        contacts: ((j['contacts'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => EmergencyContact.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        updatedAt: (j['updatedAt'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'bloodType': bloodType,
        'allergies': allergies,
        'conditions': conditions,
        'medications': medications,
        'hospital': hospital,
        'insurance': insurance,
        'insuranceNo': insuranceNo,
        'note': note,
        'contacts': contacts.map((c) => c.toJson()).toList(),
        'updatedAt': updatedAt,
      };

  Map<String, dynamic> fullJson() => {...toJson(), 'updatedAt': updatedAt};
}

class AppSettings {
  int warnDays;

  /// 主题色 key（对应 kAppPalettes），旧数据没有该字段时使用默认靛蓝。
  String theme;
  AppSettings({this.warnDays = 30, this.theme = 'blue'});
  factory AppSettings.fromJson(Map<String, dynamic>? j) => AppSettings(
      warnDays: (j?['warnDays'] as num?)?.toInt() ?? 30,
      theme: (j?['theme'] ?? 'blue').toString());
  Map<String, dynamic> toJson() => {'warnDays': warnDays, 'theme': theme};
}

class VaultDB {
  int version;
  AppSettings settings;
  List<DocItem> documents;
  List<MaterialPackage> packages;
  List<Reminder> reminders;
  EmergencyCard emergency;

  VaultDB({
    this.version = 1,
    AppSettings? settings,
    List<DocItem>? documents,
    List<MaterialPackage>? packages,
    List<Reminder>? reminders,
    EmergencyCard? emergency,
  })  : settings = settings ?? AppSettings(),
        documents = documents ?? [],
        packages = packages ?? [],
        reminders = reminders ?? [],
        emergency = emergency ?? EmergencyCard();

  factory VaultDB.fromJson(Map<String, dynamic> j) => VaultDB(
        version: (j['version'] as num?)?.toInt() ?? 1,
        settings: AppSettings.fromJson(
            j['settings'] is Map ? Map<String, dynamic>.from(j['settings']) : null),
        documents: ((j['documents'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => DocItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        packages: ((j['packages'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => MaterialPackage.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        reminders: ((j['reminders'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Reminder.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        emergency: j['emergency'] is Map
            ? EmergencyCard.fromJson(Map<String, dynamic>.from(j['emergency']))
            : EmergencyCard(),
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'settings': settings.toJson(),
        'documents': documents.map((d) => d.toJson()).toList(),
        'packages': packages.map((p) => p.toJson()).toList(),
        'reminders': reminders.map((r) => r.toJson()).toList(),
        'emergency': emergency.toJson(),
      };
}

/* ----------------------------- 密码库模型 ----------------------------- */

class VaultKdf {
  String name;
  int N;
  int r;
  int p;
  String salt;
  VaultKdf({
    this.name = 'scrypt',
    this.N = 16384,
    this.r = 8,
    this.p = 1,
    required this.salt,
  });

  factory VaultKdf.fromJson(Map<String, dynamic> j) => VaultKdf(
        name: (j['name'] ?? 'scrypt').toString(),
        N: (j['N'] as num?)?.toInt() ?? 16384,
        r: (j['r'] as num?)?.toInt() ?? 8,
        p: (j['p'] as num?)?.toInt() ?? 1,
        salt: (j['salt'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() =>
      {'name': name, 'N': N, 'r': r, 'p': p, 'salt': salt};
}

class VaultCipherText {
  String iv;
  String tag;
  String data;
  VaultCipherText({required this.iv, required this.tag, required this.data});

  factory VaultCipherText.fromJson(Map<String, dynamic> j) => VaultCipherText(
        iv: (j['iv'] ?? '').toString(),
        tag: (j['tag'] ?? '').toString(),
        data: (j['data'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'iv': iv, 'tag': tag, 'data': data};
}

class VaultRecord {
  String id;
  String createdAt;
  String updatedAt;
  VaultCipherText cipher;

  VaultRecord({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    required this.cipher,
  });

  factory VaultRecord.fromJson(Map<String, dynamic> j) => VaultRecord(
        id: (j['id'] ?? uid('s_')).toString(),
        createdAt: (j['createdAt'] ?? nowISO()).toString(),
        updatedAt: (j['updatedAt'] ?? nowISO()).toString(),
        cipher: VaultCipherText.fromJson(j),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        ...cipher.toJson(),
      };
}

class VaultFile {
  int version;
  VaultKdf kdf;
  VaultCipherText check;
  List<VaultRecord> items;
  String createdAt;

  VaultFile({
    this.version = 1,
    required this.kdf,
    required this.check,
    List<VaultRecord>? items,
    String? createdAt,
  })  : items = items ?? [],
        createdAt = createdAt ?? nowISO();

  factory VaultFile.fromJson(Map<String, dynamic> j) => VaultFile(
        version: (j['version'] as num?)?.toInt() ?? 1,
        kdf: VaultKdf.fromJson(Map<String, dynamic>.from(j['kdf'] as Map)),
        check: VaultCipherText.fromJson(Map<String, dynamic>.from(j['check'] as Map)),
        items: ((j['items'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => VaultRecord.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        createdAt: (j['createdAt'] ?? nowISO()).toString(),
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'kdf': kdf.toJson(),
        'check': check.toJson(),
        'items': items.map((e) => e.toJson()).toList(),
        'createdAt': createdAt,
      };
}

class VaultEntry {
  String id;
  String createdAt;
  String updatedAt;
  String title;
  String category;
  String username;
  String password;
  String url;
  String note;

  VaultEntry({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.title = '',
    this.category = '其他',
    this.username = '',
    this.password = '',
    this.url = '',
    this.note = '',
  });

  factory VaultEntry.fromFields(
    String id,
    String createdAt,
    String updatedAt,
    Map<String, dynamic> f,
  ) =>
      VaultEntry(
        id: id,
        createdAt: createdAt,
        updatedAt: updatedAt,
        title: (f['title'] ?? '').toString(),
        category: (f['category'] ?? '其他').toString(),
        username: (f['username'] ?? '').toString(),
        password: (f['password'] ?? '').toString(),
        url: (f['url'] ?? '').toString(),
        note: (f['note'] ?? '').toString(),
      );

  Map<String, dynamic> toFields() => {
        'title': title,
        'category': category,
        'username': username,
        'password': password,
        'url': url,
        'note': note,
      };
}
