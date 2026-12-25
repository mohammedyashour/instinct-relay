import 'package:flutter/material.dart';

import 'quran_design.dart';

const quranEmerald = Color(0xff006b55);
const quranEmeraldLight = Color(0xff0b8f70);

class QuranReaderHeader extends StatelessWidget implements PreferredSizeWidget {
  const QuranReaderHeader({
    super.key,
    required this.title,
    required this.favorite,
    required this.onBack,
    required this.onIndex,
    required this.onFavorite,
    this.height = 68,
  });
  final String title;
  final double height;
  final bool favorite;
  final VoidCallback onBack, onIndex, onFavorite;
  @override
  Size get preferredSize => Size.fromHeight(height);
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    elevation: 4,
    shadowColor: quranEmerald.withValues(alpha: .32),
    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
    clipBehavior: Clip.antiAlias,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xff004a3c), quranEmerald, quranEmeraldLight],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const IgnorePointer(child: CustomPaint(painter: _Arch())),
          SafeArea(
            bottom: false,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'رجوع',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                  color: Colors.white,
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 27,
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'فهرس السور',
                  onPressed: onIndex,
                  icon: const Icon(Icons.list_alt_rounded),
                  color: Colors.white,
                ),
                IconButton(
                  tooltip: favorite ? 'إزالة من المفضلة' : 'أضف للمفضلة',
                  onPressed: onFavorite,
                  icon: Icon(
                    favorite ? Icons.star_rounded : Icons.star_border_rounded,
                  ),
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Arch extends CustomPainter {
  const _Arch();
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final inset in [0.0, 10.0, 20.0]) {
      final w = size.width * .31 - inset;
      canvas.drawPath(
        Path()
          ..moveTo(x - w, size.height)
          ..lineTo(x - w, size.height * .68)
          ..quadraticBezierTo(
            x - w,
            size.height * .37,
            x,
            size.height * .12 + inset,
          )
          ..quadraticBezierTo(
            x + w,
            size.height * .37,
            x + w,
            size.height * .68,
          )
          ..lineTo(x + w, size.height),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Arch oldDelegate) => false;
}

class QuranPaperFrame extends StatelessWidget {
  const QuranPaperFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return Container(
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.rule),
        boxShadow: [
          BoxShadow(
            color: quranEmerald.withValues(alpha: .10),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 2),
              child: _PaperCrest(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 4, 17, 5),
              child: child,
            ),
            const SizedBox(
              height: 49,
              width: double.infinity,
              child: CustomPaint(painter: _MosqueSilhouette()),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperCrest extends StatelessWidget {
  const _PaperCrest();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: Divider(color: Color(0xff9ccfc0))),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          color: Color(0xffe2f4ee),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.menu_book_rounded,
          size: 21,
          color: quranEmerald,
        ),
      ),
      const Expanded(child: Divider(color: Color(0xff9ccfc0))),
    ],
  );
}

class _MosqueSilhouette extends CustomPainter {
  const _MosqueSilhouette();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = quranEmeraldLight.withValues(alpha: .13);
    final cx = s.width * .26;
    final h = s.height;
    canvas.drawPath(
      Path()
        ..moveTo(cx - 22, h)
        ..lineTo(cx - 22, h * .62)
        ..quadraticBezierTo(cx - 22, h * .37, cx, h * .25)
        ..quadraticBezierTo(cx + 22, h * .37, cx + 22, h * .62)
        ..lineTo(cx + 22, h)
        ..close(),
      p,
    );
    for (final (x, y) in [
      (cx - 38, h * .18),
      (cx + 39, h * .35),
      (cx + 61, h * .54),
    ]) {
      canvas.drawRect(Rect.fromLTRB(x - 2, y + 5, x + 2, h), p);
      canvas.drawPath(
        Path()
          ..moveTo(x - 4, y + 6)
          ..lineTo(x, y)
          ..lineTo(x + 4, y + 6)
          ..close(),
        p,
      );
    }
    p.color = quranEmeraldLight.withValues(alpha: .14);
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .70)
        ..quadraticBezierTo(s.width * .31, h * .41, s.width * .63, h * .85)
        ..quadraticBezierTo(s.width * .81, h, s.width, h * .48)
        ..lineTo(s.width, h)
        ..lineTo(0, h)
        ..close(),
      p,
    );
    p.color = quranEmerald.withValues(alpha: .17);
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .83)
        ..quadraticBezierTo(s.width * .35, h * 1.03, s.width * .57, h * .73)
        ..quadraticBezierTo(s.width * .81, h * .52, s.width, h * .88)
        ..lineTo(s.width, h)
        ..lineTo(0, h)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(_MosqueSilhouette oldDelegate) => false;
}

class QuranReaderMode extends StatelessWidget {
  const QuranReaderMode({
    super.key,
    required this.continuous,
    required this.onChanged,
  });
  final bool continuous;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      style: ButtonStyle(
        visualDensity: VisualDensity.standard,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 3),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? quranEmerald : c.paper,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : c.ink,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: c.rule)),
      ),
      segments: const [
        ButtonSegment(value: false, label: Text('آية بآية')),
        ButtonSegment(value: true, label: Text('قراءة متصلة')),
      ],
      selected: {continuous},
      onSelectionChanged: (values) => onChanged(values.single),
    );
  }
}

class QuranPlaybackCard extends StatelessWidget {
  const QuranPlaybackCard({
    super.key,
    required this.reciter,
    required this.ayah,
    required this.playing,
    required this.busy,
    required this.elapsed,
    required this.total,
    required this.expanded,
    required this.onToggle,
    required this.onPlay,
    this.onBookmark,
  });
  final String reciter;
  final int? ayah;
  final bool playing, busy, expanded;
  final Duration elapsed;
  final Duration? total;
  final VoidCallback onToggle, onPlay;
  final VoidCallback? onBookmark;

  String _time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    final known = total != null && total! > Duration.zero;
    final progress = known
        ? (elapsed.inMilliseconds / total!.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: c.rule),
        boxShadow: [
          BoxShadow(
            color: quranEmerald.withValues(alpha: .10),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: quranEmerald,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.square(48),
                ),
                tooltip: playing ? 'إيقاف مؤقت' : 'تشغيل',
                onPressed: busy ? null : onPlay,
                icon: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 27,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reciter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      ayah != null ? 'الآية $ayah' : 'تلاوة السورة',
                      style: TextStyle(color: c.secondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (onBookmark != null)
                IconButton(
                  tooltip: 'احفظ الآية الحالية',
                  onPressed: onBookmark,
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
              IconButton(
                tooltip: expanded ? 'طي أدوات التلاوة' : 'خيارات التلاوة',
                onPressed: onToggle,
                icon: Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Directionality(
            textDirection: TextDirection.ltr,
            child: LinearProgressIndicator(
              minHeight: 4,
              borderRadius: BorderRadius.circular(3),
              value: progress,
              color: quranEmeraldLight,
              backgroundColor: c.badge,
              semanticsLabel: 'تقدم التلاوة',
            ),
          ),
          const SizedBox(height: 2),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _time(elapsed),
                  style: TextStyle(color: c.secondary, fontSize: 12),
                ),
                Text(
                  known ? _time(total!) : '—:—',
                  style: TextStyle(color: c.secondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
