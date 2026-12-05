import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/image_history.dart';
import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Image generation page. The limit (3 a day) is enforced by the server;
/// the app only shows what native reports.
class ImageGenPage extends StatefulWidget {
  const ImageGenPage({
    super.key,
    required this.data,
    required this.onBack,
    required this.onChanged,
  });

  final Map<String, dynamic> data;
  final VoidCallback onBack;
  final VoidCallback onChanged;

  @override
  State<ImageGenPage> createState() => _ImageGenPageState();
}

class _ImageGenPageState extends State<ImageGenPage> with SingleTickerProviderStateMixin {
  // id, Arabic label, English hint added to the prompt.
  static const _styles = <(String, String, String)>[
    ('none', 'بدون نمط', ''),
    ('real', 'واقعي', 'photorealistic, natural light'),
    ('cartoon', 'كرتون', 'cartoon illustration, bold colors'),
    ('oil', 'رسم زيتي', 'oil painting, visible brush strokes'),
    ('icon', 'أيقونة', 'flat vector icon, clean background'),
    ('night', 'ليلي', 'cinematic night scene, soft glow'),
  ];

  final _ctl = TextEditingController();
  late final AnimationController _shimmer;
  List<GeneratedImage> _items = [];
  String _style = 'none';
  bool _busy = false;
  String? _error;
  int? _left;
  bool _ack = false;

  int get _limit => (widget.data['imagesDailyLimit'] as num?)?.toInt() ?? 3;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
    _ack = widget.data['imageGenNoticeAck'] == true;
    final l = (widget.data['imagesLeftToday'] as num?)?.toInt();
    _left = (l == null || l < 0) ? null : l;
    ImageHistory.load().then((v) {
      if (mounted) setState(() => _items = v);
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  Future<bool> _confirmNotice() async {
    if (_ack) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('قبل أول صورة'),
          content: const Text(
            'وصف الصورة يُرسل إلى خادمنا (Cloudflare) عشان يولّد الصورة. ما نخزّنه، ويحتاج إنترنت. لا تكتب معلومات خاصة.',
            style: TextStyle(height: 1.5),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('موافق، كمّل')),
          ],
        ),
      ),
    );
    if (ok == true) {
      setState(() => _ack = true);
      try {
        await RelayApi.preference('imageGenNoticeAck', true);
      } catch (_) {}
      return true;
    }
    return false;
  }

  Future<void> _generate() async {
    final text = _ctl.text.trim();
    if (text.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    if (!await _confirmNotice()) return;
    final hint = _styles.firstWhere((s) => s.$1 == _style).$3;
    final prompt = hint.isEmpty ? text : '$text, $hint';
    setState(() {
      _busy = true;
      _error = null;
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
    if (r['ok'] == true && r['path'] != null) {
      final item = GeneratedImage(
        path: r['path'].toString(),
        prompt: text,
        time: DateTime.now().millisecondsSinceEpoch,
      );
      final left = (r['left'] as num?)?.toInt();
      setState(() {
        _busy = false;
        _items = [item, ..._items];
        if (left != null && left >= 0) _left = left;
      });
      await ImageHistory.save(_items);
      widget.onChanged();
    } else {
      setState(() {
        _busy = false;
        _error = r['error']?.toString() ?? 'فشل التوليد';
      });
    }
  }

  Future<void> _open(GeneratedImage img) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          insetPadding: const EdgeInsets.all(14),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: InteractiveViewer(child: Image.file(File(img.path), fit: BoxFit.contain)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(img.prompt, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        final ok = await RelayApi.saveGeneratedImage(img.path);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(ok ? 'انحفظت في المعرض' : 'تعذر الحفظ في المعرض')),
                          );
                        }
                      },
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('احفظ في المعرض'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        _ctl.text = img.prompt;
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('أعد الوصف'),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setState(() => _items.remove(img));
                        ImageHistory.save(_items);
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('احذف من القائمة'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final noLeft = _left != null && _left! <= 0;
    return Column(
      children: [
        PageHeader(
          title: 'إنشاء صور',
          subtitle: 'FLUX.1 schnell · يحتاج إنترنت',
          leading: RoundBackButton(onTap: widget.onBack),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              SurfaceCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _ctl,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 600,
                      decoration: const InputDecoration(
                        hintText: 'اوصف الصورة اللي بدك إياها (الأفضل بالإنجليزي)',
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 38,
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
                      child: FilledButton.icon(
                        onPressed: (_busy || noLeft) ? null : _generate,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(_busy ? 'جاري التوليد…' : 'ولّد الصورة'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _left == null
                          ? 'الحد اليومي $_limit صور لكل مستخدم.'
                          : (noLeft
                              ? 'خلصت صور اليوم ($_limit). جرّب بكرا.'
                              : 'المتبقي اليوم: $_left من $_limit'),
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(_error!, style: TextStyle(color: p.danger, fontSize: 12.5)),
                      ),
                  ],
                ),
              ),
              if (_busy) ...[
                const SizedBox(height: 14),
                AnimatedBuilder(
                  animation: _shimmer,
                  builder: (_, _) => Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: Color.lerp(p.mintSoft, p.surface, _shimmer.value),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.line),
                    ),
                    child: Center(child: Icon(Icons.image_rounded, size: 40, color: p.muted)),
                  ),
                ),
              ],
              const SizedBox(height: 18),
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
              padding: EdgeInsetsDirectional.only(end: c == 0 ? 8 : 0),
              child: Column(
                children: [
                  for (final img in cols[c])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GestureDetector(
                        onTap: () => _open(img),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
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
