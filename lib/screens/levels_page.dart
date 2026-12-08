import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_style.dart';
import '../theme/relay_scale.dart';
import '../widgets/fanak_mascot.dart';

/// Icon for the item unlocked at [level] (index 0 = level 1, nothing to unlock).
IconData fanakItemIcon(int level) => switch (level) {
  2 => Icons.checkroom_rounded,
  3 => Icons.sports_rounded,
  4 => Icons.military_tech_rounded,
  5 => Icons.shield_rounded,
  6 => Icons.workspace_premium_rounded,
  _ => Icons.pets_rounded,
};

/// Six levels computed from points, with progress to the next one. Tap a level
/// in the timeline to preview its look (tap again to clear).
/// Layout follows the final mockup (804 design px wide, see relay_scale.dart).
class LevelsPage extends StatefulWidget {
  const LevelsPage({super.key, required this.points, required this.onBack});

  final int points;
  final VoidCallback onBack;

  @override
  State<LevelsPage> createState() => _LevelsPageState();
}

class _LevelsPageState extends State<LevelsPage> {
  int? _previewLevel;

  static const _ink = Color(0xFF0B4A38);
  static const _grey = Color(0xFF5C6B7A);

  void _togglePreview(int lv) {
    HapticFeedback.selectionClick();
    setState(() => _previewLevel = _previewLevel == lv ? null : lv);
  }

  Widget _img(String name, {double? w, double? h, BoxFit fit = BoxFit.contain, Widget? fallback}) {
    return Image.asset(
      AppStyles.hero(context.appStyleId, name),
      width: w,
      height: h,
      fit: fit,
      errorBuilder: (c, e, s) => fallback ?? SizedBox(width: w, height: h),
    );
  }

  BoxDecoration _card(double sc, {double radius = 40}) => BoxDecoration(
    color: Colors.white.withValues(alpha: 0.92),
    borderRadius: BorderRadius.circular(radius * sc),
    border: Border.all(color: Colors.white, width: 2),
    boxShadow: [
      BoxShadow(color: RelayDesign.cardShadow, blurRadius: 24 * sc, offset: Offset(0, 8 * sc)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final sc = context.relayScale;
    final points = widget.points;
    final actualLevel = FanakProgression.levelOf(points);
    final shownLevel = _previewLevel ?? actualLevel;
    final toNext = FanakProgression.pointsToNext(points);
    final total = FanakProgression.thresholds.length;
    final maxed = actualLevel >= total;
    final previewActive = _previewLevel != null;
    final progress = FanakProgression.progressToNext(points).clamp(0.0, 1.0);
    final nextThreshold = maxed ? points : FanakProgression.thresholds[actualLevel];

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [RelayDesign.skyTop, RelayDesign.skyMid, RelayDesign.skyBottom],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(28 * sc, 14 * sc, 28 * sc, 28 * sc),
          children: [
            // ---- header
            Container(
              height: 96 * sc,
              padding: EdgeInsets.symmetric(horizontal: 18 * sc),
              decoration: _card(sc, radius: 38),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'مستويات فنك',
                      key: const Key('levels_title'),
                      style: TextStyle(fontSize: 52 * sc, fontWeight: FontWeight.w800, color: _ink),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('levels_back'),
                    onTap: widget.onBack,
                    child: Container(
                      width: 76 * sc,
                      height: 70 * sc,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F1FA),
                        borderRadius: BorderRadius.circular(22 * sc),
                        border: Border.all(color: const Color(0xFFBFD8EA)),
                      ),
                      child: Icon(Icons.chevron_left_rounded, size: 52 * sc, color: const Color(0xFF2B5C8A)),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 20 * sc),
            // ---- hero
            _hero(sc, shownLevel, actualLevel, previewActive, maxed, toNext, progress, nextThreshold),
            SizedBox(height: 16 * sc),
            // ---- timeline
            _timeline(sc, actualLevel, total),
            SizedBox(height: 16 * sc),
            if (!maxed) ...[
              _rewards(sc, actualLevel + 1, nextThreshold),
              SizedBox(height: 16 * sc),
            ],
            // ---- tip
            Container(
              height: 90 * sc,
              padding: EdgeInsets.symmetric(horizontal: 28 * sc),
              decoration: _card(sc, radius: 34),
              child: Row(
                children: [
                  _img('star_gold', w: 76 * sc, h: 76 * sc,
                      fallback: Icon(Icons.star_rounded, color: const Color(0xFFF5B727), size: 60 * sc)),
                  SizedBox(width: 22 * sc),
                  Expanded(
                    child: Text(
                      'اكسب نقاط من الألعاب والسلاسل والتفاعل اليومي',
                      style: TextStyle(fontSize: 27 * sc, color: const Color(0xFF2B4C7E), fontWeight: FontWeight.w600),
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

  Widget _hero(double sc, int shownLevel, int actualLevel, bool previewActive, bool maxed, int? toNext,
      double progress, int nextThreshold) {
    return Container(
      key: const Key('levels_hero'),
      height: 403 * sc,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(44 * sc),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB9F0D8), Color(0xFF8FE3C2), Color(0xFFCFF5E3)],
        ),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [BoxShadow(color: RelayDesign.cardShadow, blurRadius: 24 * sc, offset: Offset(0, 8 * sc))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(left: 32 * sc, top: 328 * sc, width: 285 * sc, height: 75 * sc, child: _img('podium', fit: BoxFit.fill)),
            Positioned(
              left: 52 * sc,
              top: 18 * sc,
              width: 265 * sc,
              height: 345 * sc,
              child: previewActive
                  ? Padding(
                      padding: EdgeInsets.only(bottom: 40 * sc),
                      child: FanakMascot(
                        points: widget.points,
                        overrideLevel: shownLevel,
                        overrideOutfit: {for (var k = 2; k <= shownLevel; k++) k},
                        mood: FanakMood.cheer,
                        size: 260 * sc,
                      ),
                    )
                  : _img('fox_levels_hero'),
            ),
            Positioned(
              left: 314 * sc,
              top: 45 * sc,
              width: 90 * sc,
              height: 81 * sc,
              child: _img('crown_hero',
                  fallback: Icon(Icons.workspace_premium_rounded, color: const Color(0xFFF5B727), size: 70 * sc)),
            ),
            Positioned(
              left: 322 * sc,
              right: 21 * sc,
              top: 0,
              bottom: 0,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Stack(
                  children: [
                    Positioned(
                      top: 82 * sc,
                      left: 0,
                      right: 0,
                      child: Text(
                        previewActive ? 'معاينة المستوى (اضغط للإلغاء)' : 'مستوى النمو الحالي',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 28 * sc, color: _ink),
                      ),
                    ),
                    Positioned(
                      top: 128 * sc,
                      left: 0,
                      right: 0,
                      height: 95 * sc,
                      child: GestureDetector(
                        onTap: previewActive ? () => setState(() => _previewLevel = null) : null,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(30 * sc),
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Text(
                            'المستوى $shownLevel',
                            style: TextStyle(fontSize: 56 * sc, fontWeight: FontWeight.w800, color: _ink),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 240 * sc,
                      left: 0,
                      right: 0,
                      child: Text(
                        maxed ? 'نقاط فينكس: ${widget.points}' : 'نقاط فينكس: ${widget.points} / $nextThreshold',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 29 * sc, fontWeight: FontWeight.w800, color: const Color(0xFF173F34)),
                      ),
                    ),
                    Positioned(
                      top: 278 * sc,
                      left: 0,
                      right: 0,
                      height: 56 * sc,
                      child: Container(
                        key: const Key('levels_progress'),
                        padding: EdgeInsets.all(8 * sc),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(28 * sc),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20 * sc),
                          child: Container(
                            color: const Color(0xFF6E9C8F),
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: maxed ? 1.0 : math.max(progress, 0.04),
                              heightFactor: 1,
                              child: Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0xFFFFDE59), Color(0xFFF5B727)],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 346 * sc,
                      left: 0,
                      right: 0,
                      child: Text(
                        maxed ? 'وصلت لأعلى مستوى، ما شاء الله!' : 'باقي $toNext نقطة للمستوى ${actualLevel + 1}',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 23 * sc, color: _grey),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timeline(double sc, int actualLevel, int total) {
    const xs = [90.0, 210.0, 333.0, 460.0, 582.0, 707.0];
    return Container(
      key: const Key('levels_timeline'),
      height: 241 * sc,
      decoration: _card(sc, radius: 40),
      // Mockup order is physical: level 1 on the left, level 6 on the right.
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            for (var i = 0; i < total - 1; i++)
              Positioned(
                left: (xs[i] - 28 + 40) * sc,
                top: (113 - 4) * sc,
                width: (xs[i + 1] - xs[i] - 80) * sc,
                height: 8 * sc,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4 * sc),
                    color: actualLevel >= i + 2 ? const Color(0xFF1FA77D) : const Color(0xFFC3CDD6),
                  ),
                ),
              ),
            for (var i = 0; i < total; i++) _timelineNode(sc, i + 1, xs[i] - 28, actualLevel),
          ],
        ),
      ),
    );
  }

  Widget _timelineNode(double sc, int lv, double cx, int actualLevel) {
    final unlocked = actualLevel >= lv;
    final current = actualLevel == lv;
    final previewing = _previewLevel == lv;
    final d = (current ? 115.0 : 95.0) * sc;
    final ring = current || previewing
        ? const Color(0xFFF5B727)
        : (unlocked ? const Color(0xFF1FA77D) : const Color(0xFFC3CDD6));
    return Positioned(
      left: cx * sc - 60 * sc,
      top: 0,
      width: 120 * sc,
      height: 241 * sc,
      child: GestureDetector(
        key: Key('levels_node_$lv'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _togglePreview(lv),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 60 * sc - d / 2,
              top: 113 * sc - d / 2,
              width: d,
              height: d,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: ring, width: (current || previewing ? 6 : 5) * sc),
                  boxShadow: current || previewing
                      ? [BoxShadow(color: const Color(0xFFF5B727).withValues(alpha: 0.55), blurRadius: 22 * sc)]
                      : null,
                ),
                padding: EdgeInsets.all(5 * sc),
                child: ClipOval(
                  child: _img(
                    unlocked ? 'fox_lvl_$lv' : 'fox_lvl_lock',
                    fit: BoxFit.cover,
                    fallback: Container(color: unlocked ? const Color(0xFFFFE9B8) : const Color(0xFFE3E8ED)),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 60 * sc - 22 * sc,
              top: (113 + (current ? 57 : 47) - 22) * sc,
              width: 44 * sc,
              height: 44 * sc,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: unlocked ? (current ? const Color(0xFFF5B727) : const Color(0xFFF5B727)) : const Color(0xFF8A97A4),
                  border: Border.all(color: Colors.white, width: 3 * sc),
                ),
                child: Icon(
                  unlocked ? Icons.check_rounded : Icons.lock_rounded,
                  color: Colors.white,
                  size: 26 * sc,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 160 * sc,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'المستوى',
                      maxLines: 1,
                      softWrap: false,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontSize: 22 * sc,
                        fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                        color: current ? _ink : _grey,
                      ),
                    ),
                    Text(
                      '$lv',
                      style: TextStyle(
                        fontSize: 27 * sc,
                        fontWeight: FontWeight.w800,
                        color: current ? _ink : _grey,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rewards(double sc, int nextLevel, int price) {
    return Container(
      key: const Key('levels_rewards'),
      padding: EdgeInsets.fromLTRB(16 * sc, 22 * sc, 16 * sc, 18 * sc),
      decoration: _card(sc, radius: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10 * sc),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.card_giftcard_rounded, color: const Color(0xFF1F8F66), size: 54 * sc),
                    SizedBox(width: 12 * sc),
                    Text('مكافآت المستوى الجاي',
                        style: TextStyle(fontSize: 38 * sc, fontWeight: FontWeight.w800, color: _ink)),
                  ],
                ),
                SizedBox(height: 6 * sc),
                Text('عند الوصول إلى المستوى $nextLevel ستحصل على:',
                    style: TextStyle(fontSize: 26 * sc, color: _grey)),
              ],
            ),
          ),
          SizedBox(height: 14 * sc),
          Row(
            children: [
              Expanded(
                child: _rewardCard(
                  sc,
                  key: const Key('levels_reward_decor'),
                  colors: const [Color(0xFFFFF3D6), Color(0xFFFCE7B8)],
                  border: const Color(0xFFF0DCA6),
                  art: 'reward_armchair',
                  title: 'قطعة ديكور جديدة',
                  subtitle: 'كرسي مريح لغرفتك',
                  price: price,
                ),
              ),
              SizedBox(width: 10 * sc),
              Expanded(
                child: _rewardCard(
                  sc,
                  key: const Key('levels_reward_item'),
                  colors: const [Color(0xFFE2F8EE), Color(0xFFCDEFE2)],
                  border: const Color(0xFFB4E3D2),
                  art: 'reward_hoodie',
                  title: 'مكافأة المستوى $nextLevel',
                  subtitle: FanakProgression.unlockForLevel(nextLevel),
                  price: price,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rewardCard(
    double sc, {
    required Key key,
    required List<Color> colors,
    required Color border,
    required String art,
    required String title,
    required String subtitle,
    required int price,
  }) {
    return Container(
      key: key,
      height: 230 * sc,
      padding: EdgeInsets.all(12 * sc),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32 * sc),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
        border: Border.all(color: border, width: 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 190 * sc),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 2,
                        style: TextStyle(fontSize: 27 * sc, fontWeight: FontWeight.w800, color: _ink, height: 1.25)),
                    SizedBox(height: 4 * sc),
                    Text(subtitle,
                        maxLines: 3,
                        style: TextStyle(fontSize: 21 * sc, color: _grey, height: 1.25)),
                    SizedBox(height: 10 * sc),
                    Container(
                      height: 52 * sc,
                      padding: EdgeInsets.symmetric(horizontal: 10 * sc),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(26 * sc),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _img('crown_coin', w: 40 * sc, h: 40 * sc,
                              fallback: Icon(Icons.monetization_on_rounded, color: const Color(0xFFF5B727), size: 36 * sc)),
                          SizedBox(width: 6 * sc),
                          Text('$price نقطة',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(fontSize: 22 * sc, fontWeight: FontWeight.w800, color: const Color(0xFF3A2A00))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: 6 * sc),
          _img(art, w: 120 * sc, h: 120 * sc, fallback: Icon(Icons.card_giftcard_rounded, size: 60 * sc, color: _grey)),
        ],
      ),
    );
  }
}
