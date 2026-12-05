import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/offline_image_models_section.dart';
import '../services/relay_api.dart';
import '../widgets/app_poller.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class ModelsPage extends StatefulWidget {
  const ModelsPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<ModelsPage> createState() => _ModelsPageState();
}

class _ModelsPageState extends State<ModelsPage> {
  int _tab = 0;
  bool _loading = true;
  Map<String, dynamic> _state = {};
  AppPoller? _poller;
  String? _busy;

  static const _tabs = [
    ('chat', 'المحادثة'),
    ('voice', 'الأصوات'),
    ('asr', 'فهم الكلام'),
    ('vision', 'الصور والرؤية'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _poller = AppPoller(const Duration(seconds: 2), _tickRefresh);
  }

  @override
  void dispose() {
    _poller?.dispose();
    super.dispose();
  }

  Future<void> _tickRefresh() async {
    final active = (_state['activeCount'] as num?)?.toInt() ?? 0;
    if (active > 0) await _load();
  }

  Future<void> _load() async {
    try {
      final res = await RelayApi.modelsState();
      if (mounted) {
        setState(() {
          _state = res;
          _loading = false;
        });
      }
    } on PlatformException {
      if (mounted) setState(() => _loading = false);
    } on MissingPluginException {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _describeImage() async {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('اختر صورة، وبعدها بيبدأ النموذج المحلي يوصفها (قد ياخذ دقيقة).')),
    );
    final res = await RelayApi.pickAndDescribe('صف هذه الصورة بالتفصيل.');
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    final ok = res['ok'] == true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ok ? 'وصف الصورة (محلي)' : 'تعذر وصف الصورة'),
        content: SingleChildScrollView(
          child: SelectableText(
            (ok ? res['text'] : res['error'])?.toString() ?? '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _act(String action, String key) async {
    if (action == 'describe') {
      await _describeImage();
      return;
    }
    HapticFeedback.selectionClick();
    var accepted = false;
    if (action == 'download') {
      Map<String, dynamic>? model;
      for (final m in (_state['models'] as List? ?? const [])) {
        if (m is Map && m['key']?.toString() == key) model = Map<String, dynamic>.from(m);
      }
      if (model != null) {
        if (model['needsAccept'] == true) {
          if (!await _licenceDialog(model)) return;
          accepted = true;
        }
        if (model['ramOk'] == false) {
          if (!await _ramDialog(model)) return;
        }
      }
    }
    final msg = await RelayApi.modelAction(action, key, accepted: accepted);
    if (mounted && msg.isNotEmpty && msg != 'ok') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            msg == 'licence_required' ? 'لازم توافق على رخصة النموذج أولاً.' : msg,
          ),
        ),
      );
    }
    await _load();
  }

  String _gb(Object? mb) {
    final v = (mb is num ? mb.toDouble() : 0.0) / 1024.0;
    return v.toStringAsFixed(v >= 10 ? 0 : 1);
  }

  Future<bool> _licenceDialog(Map<String, dynamic> m) async {
    final lic = m['license']?.toString() ?? '';
    final url = m['licenseUrl']?.toString() ?? '';
    final label = m['label']?.toString() ?? '';
    final glm = '$lic $label ${m['key']}'.toLowerCase().contains('glmedge') ||
        '$lic $label'.toLowerCase().contains('glm-edge');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('رخصة النموذج'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('الرخصة: ${lic.isEmpty ? 'غير مذكورة' : lic}'),
              if (url.isNotEmpty) ...[
                const SizedBox(height: 6),
                SelectableText(url, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12.5)),
              ],
              const SizedBox(height: 8),
              Text(m['desc']?.toString() ?? '', style: const TextStyle(height: 1.45)),
              if (glm) ...[
                const SizedBox(height: 8),
                const Text(
                  'شرط الرخصة: لازم يظهر "Built with GLM-Edge" عند استخدامه أو مشاركة نتائجه.',
                  style: TextStyle(fontWeight: FontWeight.w700, height: 1.45),
                ),
              ],
              const SizedBox(height: 8),
              const Text('بالمتابعة تقرّ أنك قرأت الرخصة وتوافق عليها.'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('أوافق ونزّل')),
        ],
      ),
    );
    return ok == true;
  }

  Future<bool> _ramDialog(Map<String, dynamic> m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الذاكرة قد لا تكفي'),
        content: Text(
          'هذا النموذج يحتاج حوالي ${_gb(m['minRamMb'])} GB من الذاكرة، وجوالك فيه ${_gb(m['deviceRamMb'])} GB (المتاح الآن ${_gb(m['availRamMb'])} GB). ممكن يبطئ أو يسكّر التطبيق. تقدر تكمّل على مسؤوليتك.',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('كمّل رغم ذلك')),
        ],
      ),
    );
    return ok == true;
  }

  void _note(String text) {
    if (!mounted || text.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _backup(Map<String, dynamic> model) async {
    if (_busy != null) return;
    setState(() => _busy = 'جاري حفظ النسخة الاحتياطية. قد ياخذ دقائق للملفات الكبيرة، لا تسكّر التطبيق.');
    try {
      final r = await RelayApi.modelExport(model['key'].toString());
      if (r['cancelled'] == true) return;
      if (r['ok'] == true) {
        _note('انحفظت النسخة الاحتياطية');
      } else {
        _note(r['error']?.toString() ?? 'تعذر حفظ النسخة');
      }
    } on PlatformException {
      _note('تعذر حفظ النسخة');
    } on MissingPluginException {
      _note('غير متاح');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _share(Map<String, dynamic> model) async {
    if (_busy != null) return;
    try {
      final r = await RelayApi.modelShare(model['key'].toString());
      if (r['ok'] != true && r['cancelled'] != true) {
        _note(r['error']?.toString() ?? 'تعذرت المشاركة');
      }
    } on PlatformException {
      _note('تعذرت المشاركة');
    } on MissingPluginException {
      _note('غير متاح');
    }
  }

  Future<void> _import() async {
    if (_busy != null) return;
    setState(() => _busy = 'جاري استيراد النموذج والتحقق منه. قد ياخذ دقائق، لا تسكّر التطبيق.');
    try {
      final r = await RelayApi.modelImport();
      if (r['cancelled'] == true) return;
      if (r['ok'] == true) {
        final label = r['label']?.toString() ?? '';
        _note(r['already'] == true
            ? 'النموذج مثبّت من قبل${label.isEmpty ? '' : ': $label'}'
            : 'تم استيراد النموذج${label.isEmpty ? '' : ': $label'}');
        await _load();
      } else {
        _note(r['error']?.toString() ?? 'تعذر استيراد الملف');
      }
    } on PlatformException {
      _note('تعذر استيراد الملف');
    } on MissingPluginException {
      _note('غير متاح');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _confirmDelete(Map<String, dynamic> model) async {
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف النموذج'),
        content: Text('هل تريد حذف "${model['label']}" من ذاكرة الجهاز؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _act('delete', model['key'].toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final allModels = ((_state['models'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final currentCategory = _tabs[_tab].$1;
    final visible = allModels
        .where((m) => m['category'] == currentCategory)
        .toList();

    final usedMb = (_state['usedMb'] as num?)?.toDouble() ?? 0.0;
    final freeGb = (_state['freeGb'] as num?)?.toDouble() ?? 0.0;

    final isVision = currentCategory == 'vision';
    final itemCount = visible.length + (isVision ? 1 : 0);

    // One scroll for the whole screen: header, top cards and the model list
    // all move together instead of a fixed header over an inner list.
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: PageHeader(
            title: 'النماذج والذكاء المحلي',
            subtitle: 'تنزيل عند الطلب · يعمل بدون إنترنت',
            leading: RoundBackButton(onTap: widget.onBack),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: SurfaceCard(
              onTap: RelayApi.openOfflineChat,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.mintSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.smart_toy_outlined, color: p.emerald, size: 24),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المحادثة المحلية (بدون إنترنت)',
                          style: TextStyle(
                            color: p.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'تحدث مع النموذج المحمّل على جهازك',
                          style: TextStyle(color: p.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, color: p.muted),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [p.heroStart, p.heroMid, p.heroEnd],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.memory_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'تخزين النماذج على الجهاز',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'المستخدم: ${usedMb.toStringAsFixed(1)} MB  ·  المتوفر: ${freeGb.toStringAsFixed(1)} GB',
                          style: const TextStyle(
                            color: Color(0xFFD5EFE3),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy == null ? _import : null,
                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                    label: const Text('استيراد نموذج من ملف'),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: p.mintSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(Icons.info_outline_rounded, size: 16, color: p.emerald),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'النسخ الاحتياطي والاستيراد والمشاركة للنماذج ذات الملف الواحد فقط (محادثة ورؤية). نماذج الصوت وفهم الكلام عبارة عن مجلدات وما انضافت بعد. الملف ما ينثبّت إلا إذا طابق نموذجاً معروفاً.',
                          style: TextStyle(fontSize: 12, color: p.muted, height: 1.6),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_busy != null) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(color: p.emerald, backgroundColor: p.mintSoft),
                  const SizedBox(height: 4),
                  Text(_busy!, style: TextStyle(fontSize: 11.5, color: p.emerald, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: _tabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final selected = i == _tab;
                final count = allModels
                    .where((m) => m['category'] == _tabs[i].$1)
                    .length;
                return PressableScale(
                  onTap: () => setState(() => _tab = i),
                  child: AnimatedContainer(
                    duration: RelayMotion.fast,
                    curve: RelayMotion.easeOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? p.emerald : p.surface,
                      borderRadius: BorderRadius.circular(21),
                      border: Border.all(color: selected ? p.emerald : p.line),
                    ),
                    child: Text(
                      count > 0 ? '${_tabs[i].$2} ($count)' : _tabs[i].$2,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? (p.isDark ? const Color(0xFF06251C) : Colors.white)
                            : p.muted,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
        if (_loading)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator(color: p.emerald)),
          )
        else if (visible.isEmpty && !isVision)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.cloud_download_outlined,
              title: 'لا توجد نماذج في هذا القسم',
              detail: 'جرّب فتح الشاشة على جهاز Android لعرض كل النماذج.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (index.isOdd) return const SizedBox(height: 11);
                  var i = index ~/ 2;
                  if (isVision) {
                    if (i == 0) {
                      return Column(
                        children: [
                          _VisionModeCard(
                            online: _state['visionMode'] == 'online',
                            onChanged: (v) async {
                              await RelayApi.setVisionMode(v ? 'online' : 'offline');
                              await _load();
                            },
                            onTry: _describeImage,
                          ),
                          const SizedBox(height: 11),
                          const _ImageGenCard(),
                          const SizedBox(height: 11),
                          const OfflineImageModelsSection(),
                        ],
                      );
                    }
                    i -= 1;
                  }
                  return _ModelCard(
                    model: visible[i],
                    onAction: (act) => _act(act, visible[i]['key'].toString()),
                    onDelete: () => _confirmDelete(visible[i]),
                    onBackup: () => _backup(visible[i]),
                    onShare: () => _share(visible[i]),
                    busy: _busy != null,
                  );
                },
                childCount: itemCount == 0 ? 0 : itemCount * 2 - 1,
              ),
            ),
          ),
      ],
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.model,
    required this.onAction,
    required this.onDelete,
    this.onBackup,
    this.onShare,
    this.busy = false,
  });

  final Map<String, dynamic> model;
  final ValueChanged<String> onAction;
  final VoidCallback onDelete;
  final VoidCallback? onBackup;
  final VoidCallback? onShare;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final installed = model['installed'] == true;
    final selected = model['selected'] == true;
    final canSelect = model['canSelect'] == true;
    final active = model['active'] == true;
    final paused = model['paused'] == true;
    final progress = (model['progress'] as num?)?.toInt() ?? 0;
    final mb = (model['mb'] as num?)?.toInt() ?? 0;
    final gotMb = (model['gotMb'] as num?)?.toInt() ?? 0;
    final note = model['note']?.toString() ?? '';
    final isVoice = model['category'] == 'voice';
    final isSingleFile = installed &&
        model['key']?.toString().startsWith('ai:') == true &&
        (model['category'] == 'chat' || model['category'] == 'vision');

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      borderColor: selected ? p.emerald.withValues(alpha: 0.5) : p.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  model['label']?.toString() ?? '',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: p.ink,
                  ),
                ),
              ),
              if (selected)
                StatusPill(
                  label: 'مفعّل',
                  color: p.emerald,
                  icon: Icons.check_circle_rounded,
                )
              else if (installed)
                StatusPill(label: 'جاهز', color: p.emerald),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _TagChip(label: '$mb MB'),
              _TagChip(label: model['license']?.toString() ?? ''),
              if (model['ramOk'] == false) const _TagChip(label: 'الذاكرة قد لا تكفي'),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            model['desc']?.toString() ?? '',
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45),
          ),
          if (active || paused) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress / 100.0,
                minHeight: 7,
                backgroundColor: p.mintSoft,
                color: p.emerald,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              active
                  ? 'جاري التنزيل ($progress%) · $gotMb / $mb MB'
                  : 'متوقف مؤقتاً · $gotMb / $mb MB',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: p.emerald,
              ),
            ),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              note,
              style: TextStyle(fontSize: 11.5, color: p.amber),
            ),
          ],
          const SizedBox(height: 12),
          if (active)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => onAction('pause'),
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('إيقاف مؤقت'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => onAction('cancel'),
                  style: TextButton.styleFrom(foregroundColor: p.danger),
                  child: const Text('إلغاء'),
                ),
              ],
            )
          else if (!installed)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => onAction('download'),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      paused ? 'استكمال ($mb MB)' : 'تنزيل ($mb MB)',
                    ),
                  ),
                ),
                if (paused) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => onAction('cancel'),
                    style: TextButton.styleFrom(foregroundColor: p.danger),
                    child: const Text('إلغاء'),
                  ),
                ],
              ],
            )
          else
            Row(
              children: [
                if (canSelect && !selected)
                  Expanded(
                    child: FilledButton(
                      onPressed: () => onAction('select'),
                      child: const Text('استخدام'),
                    ),
                  )
                else
                  Expanded(
                    child: OutlinedButton(
                      onPressed: null,
                      child: Text(selected ? 'مفعّل حالياً' : 'مثبت وجاهز'),
                    ),
                  ),
                if (model['category'] == 'vision') ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => onAction('describe'),
                    icon: const Icon(Icons.image_search_rounded, size: 17),
                    label: const Text('جرّب صورة'),
                  ),
                ],
                if (isVoice) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => onAction('test'),
                    icon: const Icon(Icons.volume_up_rounded, size: 17),
                    label: const Text('تجربة'),
                  ),
                ],
                if (isSingleFile) ...[
                  const SizedBox(width: 4),
                  PopupMenuButton<String>(
                    enabled: !busy,
                    tooltip: 'المزيد',
                    onSelected: (v) => v == 'backup' ? onBackup?.call() : onShare?.call(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'backup', child: Text('حفظ نسخة احتياطية')),
                      PopupMenuItem(value: 'share', child: Text('مشاركة')),
                    ],
                    icon: Icon(Icons.more_vert_rounded, color: p.muted),
                  ),
                ],
                const SizedBox(width: 6),
                IconButton(
                  onPressed: onDelete,
                  icon: Icon(Icons.delete_outline_rounded, color: p.danger),
                  tooltip: 'حذف',
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: p.mintSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: p.emerald,
        ),
      ),
    );
  }
}

/// Online image generation (FLUX.1 schnell through our own Cloudflare Worker). Needs internet.
class _ImageGenCard extends StatefulWidget {
  const _ImageGenCard();

  @override
  State<_ImageGenCard> createState() => _ImageGenCardState();
}

class _ImageGenCardState extends State<_ImageGenCard> {
  final _ctl = TextEditingController();
  bool _busy = false;
  String? _path;
  String? _error;
  int _left = -1;
  bool _saved = false;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final prompt = _ctl.text.trim();
    if (prompt.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _saved = false;
    });
    Map<String, dynamic> r;
    try {
      r = await RelayApi.generateImage(prompt);
    } on PlatformException {
      r = {'ok': false, 'error': 'فشل التوليد'};
    } on MissingPluginException {
      r = {'ok': false, 'error': 'غير متاح'};
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r['ok'] == true) {
        _path = r['path']?.toString();
        _left = (r['left'] as num?)?.toInt() ?? -1;
      } else {
        _error = r['error']?.toString() ?? 'فشل التوليد';
      }
    });
  }

  Future<void> _save() async {
    final path = _path;
    if (path == null) return;
    final ok = await RelayApi.saveGeneratedImage(path);
    if (!mounted) return;
    setState(() => _saved = ok);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر الحفظ في المعرض')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'توليد صور',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: p.ink,
                  ),
                ),
              ),
              StatusPill(label: 'يحتاج إنترنت', color: p.amber),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'يولّد الصورة على خادمنا بنموذج FLUX.1 schnell (مجاني ضمن حد يومي، 3 صور يوميًا لكل مستخدم). ما يشتغل بدون إنترنت.',
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _ctl,
            minLines: 1,
            maxLines: 3,
            maxLength: 600,
            decoration: const InputDecoration(hintText: 'اوصف الصورة (الأفضل بالإنجليزي)'),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _go,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(_busy ? 'جاري التوليد…' : 'ولّد الصورة'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(fontSize: 12, color: p.danger)),
          ],
          if (_path != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(File(_path!), fit: BoxFit.cover),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saved ? null : _save,
                    icon: Icon(_saved ? Icons.check_rounded : Icons.download_rounded, size: 18),
                    label: Text(_saved ? 'انحفظت في المعرض' : 'احفظ في المعرض'),
                  ),
                ),
              ],
            ),
            if (_left >= 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('المتبقي اليوم: $_left', style: TextStyle(fontSize: 11.5, color: p.muted)),
              ),
          ],
        ],
      ),
    );
  }
}

/// Choose where "describe a picture" runs. Offline never falls back to the cloud, and online never falls back to the local model.
class _VisionModeCard extends StatelessWidget {
  const _VisionModeCard({required this.online, required this.onChanged, required this.onTry});

  final bool online;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'وصف الصور',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: p.ink),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('محلي (بدون إنترنت)')),
                ButtonSegment(value: true, label: Text('أونلاين')),
              ],
              selected: {online},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            online
                ? 'الصورة بتنرسل لخادمنا (Moondream على Cloudflare) وبتنحذف بعد الرد. مجاني ضمن حد يومي (15 لكل جهاز). ما يرجع للمحلي تلقائياً.'
                : 'الوصف بيصير على جوالك بالنموذج المحلي المنزّل تحت، والصورة ما بتطلع من الجوال. ما يرجع للإنترنت أبداً.',
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onTry,
              icon: const Icon(Icons.image_search_rounded, size: 18),
              label: const Text('جرّب صورة'),
            ),
          ),
        ],
      ),
    );
  }
}
