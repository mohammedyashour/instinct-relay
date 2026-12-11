import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class QuranColors {
  QuranColors(BuildContext context, {bool deepSurface = false})
    : dark = deepSurface || context.palette.isDark;
  final bool dark;
  Color get canvas => dark ? const Color(0xff112520) : const Color(0xfff4f0e5);
  Color get paper => dark ? const Color(0xff192f29) : const Color(0xfffffcf3);
  Color get ink => dark ? const Color(0xfff5f0de) : const Color(0xff17352b);
  Color get secondary =>
      dark ? const Color(0xffbccbc0) : const Color(0xff506258);
  Color get rule => dark ? const Color(0xff41554b) : const Color(0xffe1dac6);
  Color get badge => dark ? const Color(0xff284c3e) : const Color(0xffe4eee2);
  static const gold = Color(0xffe4ca8e);
  static const green = Color(0xff123e31);
  static const deep = Color(0xff0b3027);
  static const cream = Color(0xfffff9e9);
}

class QuranOrnament extends StatelessWidget {
  const QuranOrnament({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: const _Rosette()),
  );
}

class _Rosette extends CustomPainter {
  const _Rosette();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..color = QuranColors.gold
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
        ..color = QuranColors.gold.withValues(alpha: .32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
    canvas.drawPath(path..close(), p);
    canvas.drawCircle(c, size.width * .19, p);
    canvas.drawCircle(c, size.width * .045, p..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(_Rosette oldDelegate) => false;
}

class QuranHero extends StatelessWidget {
  const QuranHero({super.key, required this.onBack, required this.onCredits});
  final VoidCallback onBack;
  final VoidCallback onCredits;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [QuranColors.deep, QuranColors.green],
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
                color: QuranColors.cream,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const Spacer(),
              IconButton(
                onPressed: onCredits,
                tooltip: 'مصادر المصحف',
                color: QuranColors.cream,
                icon: const Icon(Icons.info_outline),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'القرآن الكريم',
                        style: TextStyle(
                          fontSize: 12,
                          color: QuranColors.gold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'المصحف',
                        style: TextStyle(
                          fontSize: 34,
                          height: 1.35,
                          color: QuranColors.cream,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'اقرأ القرآن بدون إنترنت',
                        style: TextStyle(
                          fontSize: 13,
                          color: QuranColors.cream,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 74,
                  child: Column(
                    children: const [
                      QuranOrnament(size: 65),
                      Text(
                        '١١٤ سورة',
                        style: TextStyle(color: QuranColors.gold, fontSize: 11),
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
