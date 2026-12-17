import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/util.dart';
import 'theme.dart';
import 'widgets.dart';

IconData attachmentIcon(String name) {
  final ext = fileExt(name);
  if (isImageFile(name)) return Icons.image_outlined;
  if (ext == 'pdf') return Icons.picture_as_pdf_outlined;
  if (ext == 'doc' || ext == 'docx') return Icons.description_outlined;
  if (ext == 'xls' || ext == 'xlsx' || ext == 'csv') return Icons.table_chart_outlined;
  if (isTextFile(name)) return Icons.article_outlined;
  if (ext == 'zip' || ext == 'rar' || ext == '7z') return Icons.folder_zip_outlined;
  return Icons.insert_drive_file_outlined;
}

class AttachmentTile extends StatelessWidget {
  final Attachment att;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  const AttachmentTile({
    super.key,
    required this.att,
    required this.onOpen,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(attachmentIcon(att.name), size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(att.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.ink)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      att.linked ? '引用原路径 · ${fmtBytes(att.size)}' : fmtBytes(att.size),
                      style: const TextStyle(fontSize: 11.5, color: AppColors.sub),
                    ),
                    if (att.linked) ...[
                      const SizedBox(width: 6),
                      const AppBadge('仅引用', fg: AppColors.amber, bg: AppColors.amberSoft),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onOpen,
            icon: const Icon(Icons.open_in_new, size: 18),
            tooltip: '打开',
            visualDensity: VisualDensity.compact,
          ),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.red),
              tooltip: '删除附件',
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}
