import 'dart:async';

import 'package:flutter/material.dart';

import '../services/offline_image_api.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Image-generation models (sdxl_int8, realvis, lcm) inside the Models page,
/// next to the chat / voice / vision models. Same engine as Image Studio.
class OfflineImageModelsSection extends StatefulWidget {
  const OfflineImageModelsSection({super.key, this.pollMs = 1500});
  final int pollMs;

  @override
  State<OfflineImageModelsSection> createState() => _OfflineImageModelsSectionState();
}

class _OfflineImageModelsSectionState extends State<OfflineImageModelsSection> {
  List<OfflineImageModel> _models = [];
  bool _loading = true;
  bool _failed = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(Duration(milliseconds: widget.pollMs), (_) {
      if (_models.any((m) => m.downloading)) _load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await OfflineImageApi.models();
      if (mounted) {
        setState(() {
          _models = list;
          _loading = false;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = _models.isEmpty;
        });
      }
    }
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body, style: const TextStyle(height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _download(OfflineImageModel m) async {
    final ok = await _confirm(
      'رخصة النموذج',
      'النموذج «${m.title}» يُنزَّل بحجم ${m.sizeMb} MB ويشتغل على الجهاز بدون إنترنت بعد التنزيل.\n\n'
          'الرخصة: ${m.license.isEmpty ? 'غير مذكورة' : m.license}'
          '${m.licenseUrl.isEmpty ? '' : '\n${m.licenseUrl}'}\n\n'
          'بالمتابعة تقرّ أنك قرأت الرخصة وتوافق عليها.',
      'أوافق ونزّل',
    );
    if (!ok) return;
    final r = await OfflineImageApi.download(m.id, accepted: true);
    if (r['ok'] != true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(r['error']?.toString() ?? 'تعذّر بدء التنزيل')),
      );
    }
    await _load();
  }

  Future<void> _delete(OfflineImageModel m) async {
    final ok = await _confirm('حذف النموذج', 'يُحذف «${m.title}» من الجهاز وتقدر تنزّله مرة ثانية.', 'احذف');
    if (!ok) return;
    await OfflineImageApi.delete(m.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
          child: Text(
            'نماذج توليد الصور (على الجهاز)',
            style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
        ),
        if (_loading)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (_failed)
          Text('تعذّر قراءة نماذج الصور من المحرك.', style: TextStyle(color: p.muted, fontSize: 12.5))
        else
          for (final m in _models) ...[
            _card(p, m),
            const SizedBox(height: 11),
          ],
      ],
    );
  }

  Widget _card(RelayPalette p, OfflineImageModel m) {
    final prog = m.progress.clamp(0, 100);
    Widget action;
    if (m.downloading) {
      action = Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: prog / 100, minHeight: 7, color: p.emerald, backgroundColor: p.line),
            ),
          ),
          const SizedBox(width: 8),
          Text('$prog%', style: TextStyle(color: p.muted, fontSize: 12)),
          IconButton(
            key: Key('img_pause_${m.id}'),
            onPressed: () async {
              await OfflineImageApi.pause(m.id);
              await _load();
            },
            icon: Icon(Icons.pause_circle_outline_rounded, color: p.emerald),
          ),
        ],
      );
    } else if (m.installed) {
      action = Row(
        children: [
          StatusPill(label: 'منزّل', color: p.emerald, icon: Icons.check_circle_rounded),
          const Spacer(),
          IconButton(
            key: Key('img_delete_${m.id}'),
            onPressed: () => _delete(m),
            icon: Icon(Icons.delete_outline_rounded, color: p.muted),
          ),
        ],
      );
    } else {
      action = SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: Key('img_download_${m.id}'),
          onPressed: () => _download(m),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(prog > 0 ? 'كمّل التنزيل ($prog%)' : 'نزّل ${m.sizeMb} MB'),
        ),
      );
    }
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.image_rounded, color: p.emerald, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(m.title, style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 14.5)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(m.desc, style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4)),
          const SizedBox(height: 6),
          Text(
            '${m.sizeMb} MB · يحتاج ${m.minRamMb} MB RAM · الرخصة: ${m.license}',
            style: TextStyle(color: p.muted, fontSize: 11.5),
          ),
          if (!m.ramOk)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'الذاكرة المتاحة الآن ${m.availRamMb} MB أقل من المطلوب.',
                style: TextStyle(color: p.amber, fontSize: 11.5),
              ),
            ),
          if (m.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(m.note, style: TextStyle(color: p.amber, fontSize: 11.5)),
            ),
          const SizedBox(height: 10),
          action,
        ],
      ),
    );
  }
}
