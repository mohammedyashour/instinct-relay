import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A real, distinct picture for every shop item, drawn in code (no assets),
/// so the player can tell items apart before buying. Unknown ids fall back to
/// a gift box.
class ShopItemIcon extends StatelessWidget {
  const ShopItemIcon({super.key, required this.itemId, this.size = 48});

  final String itemId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = _bg[itemId] ?? const Color(0xFFE1BEE7);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: [Colors.white, bg, bg],
          stops: const [0, 0.55, 1],
        ),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: CustomPaint(
        key: Key('shop_icon_$itemId'),
        painter: _IconPainter(itemId),
      ),
    );
  }

  static const _bg = <String, Color>{
    'acc_sunglasses': Color(0xFFFFE082),
    'acc_cap': Color(0xFF90CAF9),
    'acc_scarf': Color(0xFFA5D6A7),
    'acc_headphones': Color(0xFFCE93D8),
    'acc_backpack': Color(0xFFFFCC80),
    'game_memory': Color(0xFFB39DDB),
    'coins': Color(0xFFFFE082),
    'discount': Color(0xFFEF9A9A),
  };
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.id);
  final String id;

  Paint _p(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;
  Paint _s(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.save();
    canvas.scale(w / 100);
    switch (id) {
      case 'acc_sunglasses':
        _sunglasses(canvas);
      case 'acc_cap':
        _cap(canvas);
      case 'acc_scarf':
        _scarf(canvas);
      case 'acc_headphones':
        _headphones(canvas);
      case 'acc_backpack':
        _backpack(canvas);
      case 'game_memory':
        _memory(canvas);
      case 'coins':
        _coins(canvas);
      case 'discount':
        _ticket(canvas);
      default:
        _gift(canvas);
    }
    canvas.restore();
  }

  void _sunglasses(Canvas c) {
    c.drawLine(
      const Offset(14, 44),
      const Offset(22, 46),
      _s(const Color(0xFF5D4037), 4),
    );
    c.drawLine(
      const Offset(86, 44),
      const Offset(78, 46),
      _s(const Color(0xFF5D4037), 4),
    );
    c.drawLine(
      const Offset(44, 52),
      const Offset(56, 52),
      _s(const Color(0xFF5D4037), 4),
    );
    for (final cx in [32.0, 68.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(cx, 55), width: 30, height: 24),
        _p(const Color(0xFF263238)),
      );
      c.drawOval(
        Rect.fromCenter(center: Offset(cx, 55), width: 30, height: 24),
        _s(const Color(0xFFFFB300), 3),
      );
      c.drawOval(
        Rect.fromCenter(center: Offset(cx - 6, 50), width: 9, height: 5),
        _p(Colors.white54),
      );
    }
  }

  void _cap(Canvas c) {
    final dome = Path()
      ..moveTo(22, 58)
      ..quadraticBezierTo(24, 26, 52, 26)
      ..quadraticBezierTo(78, 26, 80, 58)
      ..close();
    c.drawPath(dome, _p(const Color(0xFF1E88E5)));
    final brim = Path()
      ..moveTo(58, 56)
      ..quadraticBezierTo(90, 54, 94, 66)
      ..quadraticBezierTo(70, 68, 54, 62)
      ..close();
    c.drawPath(brim, _p(const Color(0xFF1565C0)));
    c.drawCircle(const Offset(52, 26), 4, _p(const Color(0xFFFFC107)));
    _star(c, const Offset(46, 44), 8, _p(const Color(0xFFFFC107)));
  }

  void _star(Canvas c, Offset o, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final pt = Offset(o.dx + math.cos(a) * rr, o.dy + math.sin(a) * rr);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    c.drawPath(path, p);
  }

  void _scarf(Canvas c) {
    final band = RRect.fromRectAndRadius(
      const Rect.fromLTWH(18, 34, 64, 20),
      const Radius.circular(10),
    );
    c.drawRRect(band, _p(const Color(0xFF2E7D32)));
    final tail = Path()
      ..moveTo(58, 50)
      ..lineTo(76, 50)
      ..lineTo(80, 84)
      ..lineTo(62, 84)
      ..close();
    c.drawPath(tail, _p(const Color(0xFF388E3C)));
    for (final y in [40.0, 49.0]) {
      c.drawLine(Offset(24, y), Offset(76, y), _s(const Color(0xFFC8E6C9), 3));
    }
    for (final y in [64.0, 74.0]) {
      c.drawLine(Offset(63, y), Offset(78, y), _s(const Color(0xFFC8E6C9), 3));
    }
    for (var i = 0; i < 4; i++) {
      c.drawLine(
        Offset(64.0 + i * 5, 84),
        Offset(64.0 + i * 5, 91),
        _s(const Color(0xFF2E7D32), 2),
      );
    }
  }

  void _headphones(Canvas c) {
    c.drawArc(
      const Rect.fromLTWH(22, 22, 56, 56),
      math.pi,
      math.pi,
      false,
      _s(const Color(0xFF6A1B9A), 7),
    );
    for (final x in [20.0, 70.0]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 48, 14, 28),
          const Radius.circular(7),
        ),
        _p(const Color(0xFF8E24AA)),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 3, 54, 8, 16),
          const Radius.circular(4),
        ),
        _p(const Color(0xFFE1BEE7)),
      );
    }
  }

  void _backpack(Canvas c) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 28, 48, 54),
        const Radius.circular(14),
      ),
      _p(const Color(0xFFEF6C00)),
    );
    c.drawArc(
      const Rect.fromLTWH(38, 14, 24, 24),
      math.pi,
      math.pi,
      false,
      _s(const Color(0xFF8D4F00), 5),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 54, 32, 20),
        const Radius.circular(8),
      ),
      _p(const Color(0xFFFFA726)),
    );
    c.drawLine(
      const Offset(40, 52),
      const Offset(60, 52),
      _s(const Color(0xFF8D4F00), 3),
    );
    c.drawCircle(const Offset(50, 64), 3, _p(const Color(0xFF8D4F00)));
  }

  void _memory(Canvas c) {
    void card(double x, double y, double rot, Color col, bool face) {
      c.save();
      c.translate(x, y);
      c.rotate(rot);
      final r = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-16, -22, 32, 44),
        const Radius.circular(6),
      );
      c.drawRRect(r, _p(Colors.white));
      c.drawRRect(r, _s(col, 3));
      if (face) {
        _star(c, Offset.zero, 9, _p(col));
      } else {
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-10, -16, 20, 32),
            const Radius.circular(4),
          ),
          _p(col.withValues(alpha: 0.35)),
        );
      }
      c.restore();
    }

    card(38, 52, -0.25, const Color(0xFF5E35B1), false);
    card(62, 50, 0.2, const Color(0xFFFFB300), true);
  }

  void _coins(Canvas c) {
    for (final o in [
      const Offset(42, 62),
      const Offset(58, 50),
      const Offset(46, 40),
    ]) {
      c.drawCircle(o, 17, _p(const Color(0xFFFFC107)));
      c.drawCircle(o, 17, _s(const Color(0xFFB7791F), 3));
      c.drawCircle(o, 10, _s(const Color(0xFFB7791F), 2));
    }
  }

  void _ticket(Canvas c) {
    final r = RRect.fromRectAndRadius(
      const Rect.fromLTWH(14, 32, 72, 36),
      const Radius.circular(8),
    );
    c.drawRRect(r, _p(const Color(0xFFE53935)));
    c.drawCircle(const Offset(14, 50), 6, _p(const Color(0xFFFFCDD2)));
    c.drawCircle(const Offset(86, 50), 6, _p(const Color(0xFFFFCDD2)));
    c.drawLine(const Offset(30, 38), const Offset(70, 62), _s(Colors.white, 4));
    c.drawCircle(const Offset(34, 56), 4, _s(Colors.white, 3));
    c.drawCircle(const Offset(66, 44), 4, _s(Colors.white, 3));
  }

  void _gift(Canvas c) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(24, 40, 52, 40),
        const Radius.circular(6),
      ),
      _p(const Color(0xFFAB47BC)),
    );
    c.drawRect(
      const Rect.fromLTWH(20, 32, 60, 12),
      _p(const Color(0xFF8E24AA)),
    );
    c.drawRect(const Rect.fromLTWH(46, 32, 8, 48), _p(const Color(0xFFFFC107)));
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.id != id;
}
