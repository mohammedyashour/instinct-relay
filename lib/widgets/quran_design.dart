import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_style.dart';

class QuranColors {
  QuranColors(BuildContext context)
    : palette = context.palette,
      style = context.appStyleId;
  final RelayPalette palette;
  final String style;
  Color get canvas => palette.canvas;
  Color get paper => palette.surface;
  Color get readingPaper =>
      paper.withValues(alpha: AppStyles.surfaceOpacity(style, palette.isDark));
  Color get ink => palette.ink;
  Color get secondary => palette.muted;
  Color get rule => palette.line;
  Color get badge => palette.mintSoft;
  Color get gold => palette.amber;
  Color get green => palette.heroMid;
  Color get deep => palette.heroStart;
  Color get cream => Colors.white;
}

class QuranOrnament extends StatelessWidget {
  const QuranOrnament({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _Rosette(QuranColors(context).gold),
    ),
  );
}

class _Rosette extends CustomPainter {
  const _Rosette(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8 - math.pi / 2;
      final r = size.width * (i.isEven ? .44 : .30);
      final pt = c + Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    final arch = Path()
      ..moveTo(size.width * .04, size.height * .90)
      ..lineTo(size.width * .04, size.height * .45)
      ..quadraticBezierTo(
        size.width * .04,
        size.height * .20,
        c.dx,
        size.height * .01,
      )
      ..quadraticBezierTo(
        size.width * .96,
        size.height * .20,
        size.width * .96,
        size.height * .45,
      )
      ..lineTo(size.width * .96, size.height * .90);
    canvas.drawPath(
      arch,
      Paint()
        ..color = accent.withValues(alpha: .32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
    canvas.drawPath(path..close(), p);
    canvas.drawCircle(c, size.width * .19, p);
    canvas.drawCircle(c, size.width * .045, p..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_Rosette oldDelegate) => accent != oldDelegate.accent;
}

class QuranHero extends StatelessWidget {
  const QuranHero({super.key, required this.onBack, required this.onCredits});
  final VoidCallback onBack;
  final VoidCallback onCredits;

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.deep, c.green],
        ),
        borderRadius: BorderRadius.all(Radius.circular(25)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: onBack,
                  tooltip: 'رجوع',
                  color: c.cream,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const Spacer(),
                IconButton(
                  onPressed: onCredits,
                  tooltip: 'مصادر المصحف',
                  color: c.cream,
                  icon: const Icon(Icons.info_outline),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'القرآن الكريم',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.cream,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'المصحف',
                          style: TextStyle(
                            fontSize: 34,
                            height: 1.35,
                            color: c.cream,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'اقرأ القرآن بدون إنترنت',
                          style: TextStyle(fontSize: 13, color: c.cream),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 74,
                    child: Column(
                      children: [
                        QuranOrnament(size: 65),
                        Text(
                          '١١٤ سورة',
                          style: TextStyle(color: c.cream, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
