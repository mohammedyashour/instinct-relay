import 'package:flutter/material.dart';

import '../services/code_ai.dart';
import '../theme/app_theme.dart';

/// Capability switches for Mobile Code agent mode. Reusable in settings.
class CodeAgentPermissionsCard extends StatelessWidget {
  const CodeAgentPermissionsCard({super.key, required this.permissions});
  final CodeAgentPermissions permissions;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: permissions,
      builder: (c, _) {
        Widget row(
          String key,
          String title,
          String sub,
          bool v,
          ValueChanged<bool>? f,
        ) => SwitchListTile(
          key: Key('perm_$key'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            title,
            style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(sub, style: TextStyle(color: p.muted, fontSize: 11.5)),
          value: v,
          onChanged: f,
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'صلاحيات الوكيل',
              style: TextStyle(
                color: p.ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            Text(
              'كلها داخل مجلد المشروع فقط، وكل تعديل ياخذ نسخة قبله.',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            row(
              'read',
              'قراءة الملفات',
              'يشوف الكود ليفهم المشروع',
              permissions.readFiles,
              (v) => permissions.set(read: v),
            ),
            row(
              'edit',
              'تعديل ملفات موجودة',
              'مفعّل افتراضياً',
              permissions.editFiles,
              (v) => permissions.set(edit: v),
            ),
            row(
              'create',
              'إنشاء ملفات جديدة',
              'مفعّل افتراضياً',
              permissions.createFiles,
              (v) => permissions.set(create: v),
            ),
            row(
              'delete',
              'حذف ملفات',
              'مغلق افتراضياً. وإذا فُتح، كل حذف يحتاج تأكيدك',
              permissions.deleteFiles,
              (v) => permissions.set(delete: v),
            ),
            row('run', 'تشغيل الكود', 'قريباً', false, null),
            row('git', 'Git', 'قريباً', false, null),
          ],
        );
      },
    );
  }
}
