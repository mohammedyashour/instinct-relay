import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/quran_design.dart';
import '../widgets/quran_reader_chrome.dart'
    show quranEmerald, quranEmeraldLight;

const _phrases = ['سبحان الله', 'الحمد لله', 'الله أكبر', 'أستغفر الله'];
const _targets = [33, 99, 100];
const _storage = 'relay_tasbih_v1';

String _digits(int n) =>
    n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();

class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> {
  SharedPreferences? _prefs;
  List<int> _counts = List.filled(_phrases.length, 0);
  int _phrase = 0;
  int _target = 33;
  bool _haptic = true;
  static Future<void> _pending = Future<void>.value();
  bool _saveError = false;
  bool _loaded = false;

  int get _count => _counts[_phrase];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await _pending;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_storage) ?? [];
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        if (raw.length == _phrases.length + 3) {
          final phrase = int.tryParse(raw[0]);
          if (phrase != null && phrase >= 0 && phrase < _phrases.length)
            _phrase = phrase;
          final target = int.tryParse(raw[1]);
          if (_targets.contains(target)) _target = target!;
          _haptic = raw[2] != '0';
          _counts = [
            for (final entry in raw.skip(3))
              math.max(0, int.tryParse(entry) ?? 0),
          ];
        }
        _loaded = true;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _saveError = true;
          _loaded = true;
        });
    }
  }

  void _change(VoidCallback update) {
    setState(update);
    final prefs = _prefs;
    if (prefs == null) return;
    final snapshot = [
      _phrase.toString(),
      _target.toString(),
      _haptic ? '1' : '0',
      ..._counts.map((n) => n.toString()),
    ];
    _pending = _pending.then((_) async {
      try {
        final ok = await prefs.setStringList(_storage, snapshot);
        if (mounted && _saveError == ok) setState(() => _saveError = !ok);
      } catch (_) {
        if (mounted && !_saveError) setState(() => _saveError = true);
      }
    });
  }

  void _increment() {
    _change(() => _counts[_phrase]++);
    if (_haptic) {
      unawaited(
        _count == _target
            ? HapticFeedback.mediumImpact()
            : HapticFeedback.selectionClick(),
      );
    }
  }

  Future<void> _reset() async {
    final phrase = _phrase;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تصفير العداد؟'),
          content: Text('سيتم تصفير عدّاد «${_phrases[phrase]}» فقط.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('تصفير'),
            ),
          ],
        ),
      ),
    );
    if (mounted && ok == true) _change(() => _counts[phrase] = 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    final reached = _count >= _target;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: c.canvas,
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xff00483a), quranEmeraldLight],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'رجوع',
                    color: Colors.white,
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Expanded(
                    child: Text(
                      'المسبحة الإلكترونية',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: _haptic ? 'إيقاف الاهتزاز' : 'تشغيل الاهتزاز',
                    color: Colors.white,
                    onPressed: !_loaded
                        ? null
                        : () => _change(() => _haptic = !_haptic),
                    icon: Icon(
                      _haptic
                          ? Icons.vibration_rounded
                          : Icons.phone_android_rounded,
                    ),
                  ),
                ],
              ),
            ),
            if (!_loaded)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final dial = math
                        .min(
                          262.0,
                          math.min(
                            bounds.maxWidth - 42,
                            bounds.maxHeight *
                                (bounds.maxWidth < 350 ? .33 : .46),
                          ),
                        )
                        .clamp(130.0, 262.0)
                        .toDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 470),
                          child: Column(
                            children: [
                              _card(
                                c,
                                Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: Text(
                                          'اختر الذكر',
                                          style: _style(
                                            c.secondary,
                                            12,
                                            FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      LayoutBuilder(
                                        builder: (context, chipBounds) {
                                          const gap = 6.0;
                                          final columns =
                                              chipBounds.maxWidth < 300 ||
                                                  MediaQuery.textScalerOf(
                                                        context,
                                                      ).scale(12) >
                                                      14
                                              ? 2
                                              : 4;
                                          final itemWidth =
                                              (chipBounds.maxWidth -
                                                  (columns - 1) * gap) /
                                              columns;
                                          return Wrap(
                                            spacing: gap,
                                            runSpacing: gap,
                                            children: [
                                              for (
                                                var i = 0;
                                                i < _phrases.length;
                                                i++
                                              )
                                                SizedBox(
                                                  width: itemWidth,
                                                  child: _Choice(
                                                    label: _phrases[i],
                                                    selected: _phrase == i,
                                                    onTap: () => _change(
                                                      () => _phrase = i,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  reached ? 'تمّ بلوغ الهدف' : 'الذكر الحالي',
                                  style: _style(
                                    reached
                                        ? (c.palette.isDark
                                              ? const Color(0xffefd08b)
                                              : const Color(0xff805917))
                                        : (c.palette.isDark
                                              ? const Color(0xff9cdfc7)
                                              : quranEmerald),
                                    12,
                                    FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                _phrases[_phrase],
                                style: TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  color: c.ink,
                                  fontSize: 36,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 7),
                              _Dial(
                                count: _count,
                                target: _target,
                                size: dial,
                                onTap: _increment,
                              ),
                              const SizedBox(height: 8),
                              _card(
                                c,
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 5,
                                    children: [
                                      Text(
                                        'الهدف',
                                        style: _style(
                                          c.ink,
                                          13,
                                          FontWeight.w800,
                                        ),
                                      ),
                                      Wrap(
                                        spacing: 5,
                                        children: [
                                          for (final n in _targets)
                                            _Choice(
                                              label: _digits(n),
                                              selected: n == _target,
                                              onTap: () =>
                                                  _change(() => _target = n),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  TextButton.icon(
                                    onPressed: _count == 0
                                        ? null
                                        : () =>
                                              _change(() => _counts[_phrase]--),
                                    icon: const Icon(
                                      Icons.undo_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('تراجع'),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    onPressed: _count == 0 ? null : _reset,
                                    icon: const Icon(
                                      Icons.restart_alt_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('تصفير'),
                                  ),
                                ],
                              ),
                              Text(
                                _saveError
                                    ? 'تعذّر حفظ العدّاد على هذا الجهاز'
                                    : 'يُحفظ عدّاد كل ذكر تلقائيّاً على جهازك',
                                style: _style(c.secondary, 11, FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

TextStyle _style(Color color, double size, FontWeight weight) => TextStyle(
  fontFamily: 'Cairo',
  color: color,
  fontSize: size,
  fontWeight: weight,
);

Widget _card(QuranColors c, Widget child) => Container(
  width: double.infinity,
  decoration: BoxDecoration(
    color: c.paper,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: c.rule),
  ),
  child: child,
);

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? quranEmerald : c.canvas,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? quranEmerald : c.rule),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: _style(
                  selected ? Colors.white : c.ink,
                  12,
                  FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dial extends StatelessWidget {
  const _Dial({
    required this.count,
    required this.target,
    required this.size,
    required this.onTap,
  });
  final int count, target;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: CustomPaint(
              painter: _Beads(
                (count / target).clamp(0.0, 1.0),
                c.palette.isDark ? c.rule : const Color(0xffb9dcce),
                count >= target
                    ? (c.palette.isDark
                          ? const Color(0xffd6ab5c)
                          : const Color(0xff9a742e))
                    : quranEmeraldLight,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(size * .085),
            child: Semantics(
              button: true,
              label: 'زد العدّاد',
              value: '${_digits(count)} من ${_digits(target)}',
              excludeSemantics: true,
              onTap: onTap,
              child: Material(
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                color: quranEmerald,
                elevation: 4,
                shadowColor: quranEmerald.withValues(alpha: .38),
                child: Ink(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: Alignment(-.32, -.5),
                      radius: .95,
                      colors: [Color(0xff0c8769), Color(0xff004d3e)],
                    ),
                  ),
                  child: InkWell(
                    onTap: onTap,
                    customBorder: const CircleBorder(),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _digits(count),
                                style: _style(
                                  Colors.white,
                                  size * .26,
                                  FontWeight.w900,
                                ).copyWith(height: 1.08),
                              ),
                            ),
                          ),
                          Text(
                            'من ${_digits(target)}',
                            style: _style(
                              const Color(0xffc2f0e0),
                              math.max(12, size * .055),
                              FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 23,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Beads extends CustomPainter {
  const _Beads(this.progress, this.track, this.fill);
  final double progress;
  final Color track, fill;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * .465;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = track.withValues(alpha: .52)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (var i = 0; i < 33; i++) {
      final a = 2 * math.pi * i / 33 - math.pi / 2;
      final point = center + Offset(math.cos(a) * radius, math.sin(a) * radius);
      final filled = i < (33 * progress).floor();
      canvas.drawCircle(
        point,
        i == 0 ? 4.7 : 3.0,
        Paint()..color = filled ? fill : track,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Beads oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.track != track ||
      oldDelegate.fill != fill;
}
