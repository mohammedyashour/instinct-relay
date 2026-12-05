import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/image_history.dart';
import '../services/offline_image_api.dart';
import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Offline image studio. Everything runs on the phone through OfflineImageApi.
/// There is NO online fallback: if the engine fails the page shows the error.
class ImageStudioPage extends StatefulWidget {
  const ImageStudioPage({super.key, required this.onBack, this.pollMs = 800});
  final VoidCallback onBack;
  final int pollMs;

  @override
  State<ImageStudioPage> createState() => _ImageStudioPageState();
}

class _ImageStudioPageState extends State<ImageStudioPage> {
  static const _styles = <(String, String, String)>[
    ('none', 'بدون نمط', ''),
    ('real', 'واقعي', 'photorealistic, natural light'),
    ('cartoon', 'كرتون', 'cartoon illustration, bold colors'),
    ('oil', 'رسم زيتي', 'oil painting, visible brush strokes'),
    ('icon', 'أيقونة', 'flat vector icon, clean background'),
    ('night', 'ليلي', 'cinematic night scene, soft glow'),
  ];

  final _ctl = TextEditingController();
  Timer? _poll;
  List<OfflineImageModel> _models = [];
  OfflineImageStatus _st = OfflineImageStatus.fromMap(const {});
  List<GeneratedImage> _items = [];
  String? _modelId;
  int _size = 0;
  int _steps = 4;
  String _style = 'none';
  int _seed = 0;
  String _prompt = '';
  String? _error;
  String? _resultPath;
  bool _loadingModels = true;
  bool _saved = false;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _refreshModels();
    _readStatus();
    ImageHistory.load().then((v) {
      if (mounted) setState(() => _items = v);
    });
    _poll = Timer.periodic(Duration(milliseconds: widget.pollMs), (_) => _tick());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  OfflineImageModel? get _model {
    for (final m in _models) {
      if (m.id == _modelId) return m;
    }
    return null;
  }

  bool get _active => _st.busy;

  bool _anyDownloading() => _models.any((m) => m.downloading);

  Future<void> _tick() async {
    if (_active) await _readStatus();
    if (_anyDownloading()) await _refreshModels();
  }

  Future<void> _refreshModels() async {
    List<OfflineImageModel> list;
    try {
      list = await OfflineImageApi.models();
    } catch (e) {
      if (mounted) setState(() => _loadingModels = false);
      return;
    }
    if (!mounted) return;
    setState(() {
      _models = list;
      _loadingModels = false;
      if (_modelId == null || _model == null) {
        if (list.isNotEmpty) {
          _selectModel(list.firstWhere((m) => m.installed, orElse: () => list.first).id);
        }
      }
    });
  }

  void _selectModel(String id) {
    _modelId = id;
    final m = _model;
    if (m == null) return;
    _size = m.defSize != 0 ? m.defSize : (m.sizes.isNotEmpty ? m.sizes.first : 0);
    _steps = m.defSteps != 0 ? m.defSteps : (m.steps.isNotEmpty ? m.steps.first : 0);
  }

  Future<void> _readStatus() async {
    OfflineImageStatus s;
    try {
      s = await OfflineImageApi.status();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final state = s.state;
    setState(() => _st = s);
    if (state == 'done' && !_handled) {
      _handled = true;
      final path = s.path;
      if (path.isNotEmpty) {
        final item = GeneratedImage(
          path: path,
          prompt: _prompt.isEmpty ? _ctl.text.trim() : _prompt,
          time: DateTime.now().millisecondsSinceEpoch,
        );
        setState(() {
          _resultPath = path;
          _saved = false;
          _items = [item, ..._items.where((e) => e.path != path)];
        });
        await ImageHistory.save(_items);
      }
    } else if (state == 'error') {
      _handled = true;
      setState(() => _error = s.error.isEmpty ? 'فشل التوليد' : s.error);
    } else if (state == 'canceled') {
      _handled = true;
    }
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Text(body, style: const TextStyle(height: 1.5)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
          ],
        ),
      ),
    );
    return ok == true;
  }

  Future<void> _download(OfflineImageModel m) async {
    final lic = m.license;
    final url = m.licenseUrl;
    final ok = await _confirm(
      'رخصة النموذج',
      'النموذج «${m.title}» يُنزَّل بحجم ${m.sizeMb} MB ويشتغل على الجهاز بدون إنترنت بعد التنزيل.\n\n'
          'الرخصة: ${lic.isEmpty ? 'غير مذكورة' : lic}'
          '${url.isEmpty ? '' : '\n$url'}\n\n'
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
    await _refreshModels();
  }

  Future<void> _delete(OfflineImageModel m) async {
    final ok = await _confirm('حذف النموذج', 'يُحذف «${m.title}» من الجهاز وتقدر تنزّله مرة ثانية.', 'احذف');
    if (!ok) return;
    await OfflineImageApi.delete(m.id);
    await _refreshModels();
  }

  Future<void> _generate() async {
    final m = _model;
    final text = _ctl.text.trim();
    if (m == null || text.isEmpty || _active) return;
    FocusScope.of(context).unfocus();
    if (!m.ramOk) {
      final go = await _confirm(
        'الذاكرة قد لا تكفي',
        'هذا النموذج يحتاج حوالي ${m.minRamMb} MB من الذاكرة، والمتاح الآن ${m.availRamMb} MB. ممكن يبطئ أو يسكّر التطبيق. تكمّل؟',
        'كمّل',
      );
      if (!go) return;
    }
    final hint = _styles.firstWhere((s) => s.$1 == _style).$3;
    final prompt = hint.isEmpty ? text : '$text, $hint';
    final seed = Random().nextInt(1 << 31);
    setState(() {
      _error = null;
      _resultPath = null;
      _handled = false;
      _prompt = text;
      _seed = seed;
    });
    Map<String, Object?> r;
    try {
      r = await OfflineImageApi.start(m.id, prompt, size: _size, steps: _steps, seed: seed);
    } on PlatformException catch (e) {
      r = {'ok': false, 'error': e.message ?? 'فشل البدء'};
    } on MissingPluginException {
      r = {'ok': false, 'error': 'محرك الصور غير متاح في هذا الإصدار'};
    }
    if (!mounted) return;
    if (r['ok'] != true) {
      setState(() => _error = r['error']?.toString() ?? 'فشل البدء');
      return;
    }
    await _readStatus();
  }

  Future<void> _cancel() async {
    await OfflineImageApi.cancel();
    await _readStatus();
  }

  Future<void> _save(String path) async {
    final ok = await RelayApi.saveGeneratedImage(path);
    if (!mounted) return;
    setState(() => _saved = ok);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'انحفظت في المعرض' : 'تعذر الحفظ في المعرض')),
    );
  }

  String _logText() {
    final lines = _st.log.split('\n');
    final head = <String>[
      'model=${_modelId ?? '-'} size=$_size steps=$_steps seed=$_seed',
      'state=${_st.state} phase=${_st.phase} step=${_st.step}/${_st.steps}',
      'elapsed=${_st.elapsedMs}ms ms/step=${_st.msPerStep}',
      'rss=${_st.rssMb}MB peak=${_st.peakRssMb}MB avail=${_st.availRamMb}MB',
    ];
    return [...head, ...lines.where((e) => e.trim().isNotEmpty)].join('\n');
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = _model;
    return Column(
      children: [
        PageHeader(
          title: 'استوديو الصور',
          subtitle: 'على الجهاز · بدون إنترنت',
          leading: RoundBackButton(onTap: widget.onBack),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            children: [
              _promptCard(p, m),
              if (_active) ...[const SizedBox(height: 12), _progressCard(p)],
              if (_error != null) ...[const SizedBox(height: 12), _errorCard(p)],
              if (_resultPath != null && !_active) ...[const SizedBox(height: 12), _resultCard(p, _resultPath!)],
              const SizedBox(height: 18),
              Text('النموذج', style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              _modelsRow(p),
              if (m != null) ...[
                const SizedBox(height: 14),
                _settingsCard(p, m),
                if (!m.ramOk) ...[const SizedBox(height: 12), _ramWarning(p, m)],
              ],
              if (_st.state != 'idle' || _st.log.isNotEmpty) ...[
                const SizedBox(height: 12),
                _logCard(p),
              ],
              const SizedBox(height: 20),
              Text('صوري', style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 10),
              if (_items.isEmpty)
                Text('ما ولّدت صور بعد.', style: TextStyle(color: p.muted, fontSize: 13))
              else
                _masonry(p),
            ],
          ),
        ),
      ],
    );
  }

  Widget _promptCard(RelayPalette p, OfflineImageModel? m) {
    final ready = m != null && m.installed;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('studioPrompt'),
            controller: _ctl,
            minLines: 2,
            maxLines: 4,
            maxLength: 600,
            decoration: const InputDecoration(hintText: 'اوصف الصورة (الأفضل بالإنجليزي)'),
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final s in _styles)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(s.$2),
                      selected: _style == s.$1,
                      onSelected: (_) => setState(() => _style = s.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              key: const Key('studioGenerate'),
              onPressed: (ready && !_active) ? _generate : null,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(
                _active ? 'جاري التوليد…' : (ready ? 'ولّد الصورة' : (m == null ? 'ما في نموذج' : 'نزّل النموذج أولاً')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressCard(RelayPalette p) {
    final step = _st.step;
    final steps = _st.steps;
    final loading = _st.state == 'loading';
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  loading ? 'جاري تحميل النموذج في الذاكرة…' : 'جاري التوليد · ${_st.phase}',
                  style: TextStyle(color: p.ink, fontWeight: FontWeight.w700),
                ),
              ),
              Text(steps > 0 ? '$step / $steps' : '', style: TextStyle(color: p.emerald, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (steps > 0 && !loading) ? (step / steps).clamp(0.0, 1.0) : null,
              minHeight: 8,
              color: p.emerald,
              backgroundColor: p.line,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'الوقت ${(_st.elapsedMs / 1000).toStringAsFixed(1)} ث · الذاكرة ${_st.rssMb} MB',
            style: TextStyle(color: p.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const Key('studioCancel'),
              onPressed: _cancel,
              icon: const Icon(Icons.stop_rounded, size: 18),
              label: const Text('إلغاء التوليد'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorCard(RelayPalette p) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.danger.withValues(alpha: 0.5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, color: p.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${_error!}\nما في رجوع تلقائي للأونلاين. جرّب نموذج أخف أو دقة أقل.',
                style: TextStyle(color: p.ink, fontSize: 12.5, height: 1.5),
              ),
            ),
          ],
        ),
      );

  Widget _resultCard(RelayPalette p, String path) => SurfaceCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                File(path),
                fit: BoxFit.cover,
                width: double.infinity,
                errorBuilder: (_, _, _) => Container(
                  height: 160,
                  color: p.mintSoft,
                  child: Icon(Icons.broken_image_rounded, color: p.muted),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('studioSave'),
                onPressed: () => _save(path),
                icon: Icon(_saved ? Icons.check_rounded : Icons.download_rounded, size: 18),
                label: Text(_saved ? 'انحفظت في المعرض' : 'احفظ في المعرض'),
              ),
            ),
          ],
        ),
      );

  Widget _modelsRow(RelayPalette p) {
    if (_loadingModels) {
      return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));
    }
    if (_models.isEmpty) {
      return Text('تعذّر قراءة قائمة النماذج من محرك الصور.', style: TextStyle(color: p.muted, fontSize: 13));
    }
    return SizedBox(
      height: 226,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _models.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => _modelCard(p, _models[i]),
      ),
    );
  }

  Widget _modelCard(RelayPalette p, OfflineImageModel m) {
    final id = m.id;
    final sel = _modelId == id;
    final installed = m.installed;
    final downloading = m.downloading;
    final prog = m.progress.clamp(0, 100);
    Widget action;
    if (downloading) {
      action = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: prog / 100, minHeight: 6, color: p.emerald, backgroundColor: p.line),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text('جاري التنزيل $prog%', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 11)),
              ),
              InkWell(
                key: Key('pause_$id'),
                onTap: () async {
                  await OfflineImageApi.pause(id);
                  await _refreshModels();
                },
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.pause_circle_outline_rounded, size: 22, color: p.emerald),
                ),
              ),
            ],
          ),
        ],
      );
    } else if (installed) {
      action = Row(
        children: [
          StatusPill(label: 'جاهز', color: p.emerald, icon: Icons.check_circle_rounded),
          const Spacer(),
          InkWell(
            key: Key('delete_$id'),
            onTap: () => _delete(m),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.delete_outline_rounded, size: 22, color: p.muted),
            ),
          ),
        ],
      );
    } else {
      action = SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: Key('download_$id'),
          onPressed: () => _download(m),
          icon: const Icon(Icons.download_rounded, size: 16),
          label: Text(prog > 0 ? 'كمّل التنزيل' : 'نزّل ${m.sizeMb} MB'),
        ),
      );
    }
    final note = m.note;
    return GestureDetector(
      onTap: () => setState(() => _selectModel(id)),
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: sel ? p.emerald : p.line, width: sel ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    m.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
                Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: sel ? p.emerald : p.muted, size: 20),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              m.desc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.muted, fontSize: 11.5),
            ),
            const SizedBox(height: 4),
            Text(
              '${m.sizeMb} MB · يحتاج ${m.minRamMb} MB RAM',
              style: TextStyle(color: p.muted, fontSize: 10.5),
            ),
            if (note.isNotEmpty)
              Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.amber, fontSize: 10.5)),
            const Spacer(),
            action,
          ],
        ),
      ),
    );
  }

  Widget _settingsCard(RelayPalette p, OfflineImageModel m) {
    final stepOpts = [...m.steps]..sort();
    final lo = stepOpts.isEmpty ? _steps : stepOpts.first;
    final hi = stepOpts.isEmpty ? _steps : stepOpts.last;
    final steps = _steps.clamp(lo, hi);
    final sizes = m.sizes;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('الخطوات', style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 13)),
              const Spacer(),
              Text('$steps', style: TextStyle(color: p.emerald, fontWeight: FontWeight.w800)),
            ],
          ),
          if (hi > lo)
            Slider(
              key: const Key('studioSteps'),
              value: steps.toDouble(),
              min: lo.toDouble(),
              max: hi.toDouble(),
              divisions: hi - lo,
              onChanged: _active ? null : (v) => setState(() => _steps = v.round()),
            ),
          Text('خطوات أقل = أسرع وأخف، أكثر = تفاصيل أحسن.', style: TextStyle(color: p.muted, fontSize: 11.5)),
          if (sizes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('الدقة', style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < sizes.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: i == sizes.length - 1 ? 0 : 8),
                      child: GestureDetector(
                        onTap: _active ? null : () => setState(() => _size = sizes[i]),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _size == sizes[i] ? p.mintSoft : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _size == sizes[i] ? p.emerald : p.line),
                          ),
                          child: Text(
                            '${sizes[i]} × ${sizes[i]}',
                            style: TextStyle(color: p.ink, fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _ramWarning(RelayPalette p, OfflineImageModel m) => Container(
        key: const Key('studioRamWarning'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.amberSoft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.amber.withValues(alpha: 0.5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.memory_rounded, color: p.amber, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'الذاكرة المتاحة الآن ${m.availRamMb} MB (إجمالي الجهاز ${m.deviceRamMb} MB) وهذا النموذج يحتاج ${m.minRamMb} MB. ممكن يتأخر أو يسكّر التطبيق. سكّر التطبيقات الثانية أو جرّب نموذجاً أخف.',
                style: TextStyle(color: p.ink, fontSize: 12.5, height: 1.5),
              ),
            ),
          ],
        ),
      );

  Widget _logCard(RelayPalette p) => SurfaceCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.terminal_rounded, size: 18, color: p.emerald),
                const SizedBox(width: 6),
                Text('سجل الأداء (RAM والوقت)', style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 13)),
                const Spacer(),
                IconButton(
                  key: const Key('studioCopyLog'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _logText()));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اننسخ السجل')));
                  },
                  icon: Icon(Icons.copy_rounded, size: 18, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                _logText(),
                style: TextStyle(color: p.ink, fontSize: 11, height: 1.45, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
      );

  Widget _masonry(RelayPalette p) {
    final cols = <List<GeneratedImage>>[[], []];
    for (var i = 0; i < _items.length; i++) {
      cols[i % 2].add(_items[i]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var c = 0; c < 2; c++)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: c == 0 ? 10 : 0),
              child: Column(
                children: [
                  for (final img in cols[c])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _resultPath = img.path;
                          _saved = false;
                        }),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.file(
                            File(img.path),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorBuilder: (_, _, _) => Container(
                              height: 120,
                              color: p.mintSoft,
                              child: Icon(Icons.broken_image_rounded, color: p.muted),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
