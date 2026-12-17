import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;

import '../core/store.dart';
import 'widgets.dart';

const _allFiles = XTypeGroup(label: '所有文件');

/// 打开系统文件选择框（可多选），返回绝对路径列表；取消返回空。
Future<List<String>> pickLocalFiles({bool multiple = true}) async {
  try {
    if (multiple) {
      final list = await openFiles(acceptedTypeGroups: const [_allFiles]);
      return list.map((e) => e.path).where((e) => e.isNotEmpty).toList();
    }
    final f = await openFile(acceptedTypeGroups: const [_allFiles]);
    return f == null || f.path.isEmpty ? const [] : [f.path];
  } catch (_) {
    return const [];
  }
}

Future<String?> pickLocalDirectory() async {
  try {
    return await getDirectoryPath();
  } catch (_) {
    return null;
  }
}

/// 把文件保存到用户选择的位置；Android 或对话框不可用时写到应用的 exports 目录。
/// 返回实际保存路径；用户取消返回 null。
Future<String?> saveUserBytes(
  BuildContext context,
  AppStore store,
  Uint8List bytes,
  String suggestedName,
) async {
  if (!Platform.isAndroid) {
    try {
      final loc = await getSaveLocation(suggestedName: suggestedName);
      if (loc == null) return null;
      final f = File(loc.path);
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(bytes, flush: true);
      return f.path;
    } catch (_) {
      // 落到本地导出目录
    }
  }
  final fallback = File(p.join(store.exportsDir, suggestedName));
  fallback.parent.createSync(recursive: true);
  fallback.writeAsBytesSync(bytes, flush: true);
  return fallback.path;
}

Future<void> openLocalPath(BuildContext context, String path) async {
  try {
    final f = File(path);
    if (!f.existsSync()) {
      toast(context, '文件不存在，可能已被移动或删除', error: true);
      return;
    }
    final r = await OpenFilex.open(path);
    if (r.type != ResultType.done && context.mounted) {
      toast(context, '无法打开文件：${r.message}', error: true);
    }
  } catch (e) {
    if (context.mounted) toast(context, '无法打开文件：$e', error: true);
  }
}

Future<void> revealLocalPath(BuildContext context, String path) async {
  if (!Platform.isWindows) {
    toast(context, '当前系统暂不支持直接定位文件夹', error: false);
    return;
  }
  try {
    if (FileSystemEntity.isDirectorySync(path)) {
      await Process.start('explorer.exe', [path]);
    } else {
      await Process.start('explorer.exe', ['/select,', path]);
    }
  } catch (e) {
    if (context.mounted) toast(context, '无法打开文件夹：$e', error: true);
  }
}

/// 打开前确认是否使用系统对话框，返回导入文件的字节与文件名。
class PickedFileData {
  final String name;
  final Uint8List bytes;
  PickedFileData(this.name, this.bytes);
}

Future<PickedFileData?> pickSingleFileBytes() async {
  final paths = await pickLocalFiles(multiple: false);
  if (paths.isEmpty) return null;
  final f = File(paths.first);
  if (!f.existsSync()) return null;
  return PickedFileData(p.basename(f.path), f.readAsBytesSync());
}
