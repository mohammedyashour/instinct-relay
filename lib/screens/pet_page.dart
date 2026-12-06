import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/fanak_state.dart';
import '../widgets/ui_kit.dart';
import 'levels_page.dart';
import 'shop_page.dart';
import '../services/game_points.dart';
import '../services/shop.dart';

/// Fanak's page: big pet, mood, level progress and the wardrobe of unlocked items.
class PetPage extends StatelessWidget {
  const PetPage({
    super.key,
    required this.data,
    required this.onBack,
    required this.onOpenLevels,
  });

  final Map<String, dynamic> data;
  final VoidCallback onBack;
  final VoidCallback onOpenLevels;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final points = fanakPoints(data);
    final level = FanakProgression.levelOf(points);
    final mood = fanakMoodFor(data);
    final toNext = FanakProgression.pointsToNext(points);
    final quote = FanakProgression.quote(mood, DateTime.now().day);
    return Column(
      children: [
        PageHeader(
          title: 'فنك',
          subtitle:
              '${FanakProgression.titleForLevel(level)} · ${FanakProgression.stageForLevel(level)}',
          leading: RoundBackButton(onTap: onBack),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [p.heroStart, p.heroMid, p.heroEnd],
                  ),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    FanakMascot(points: points, mood: mood, size: 200),
                    const SizedBox(height: 10),
                    Text(
                      quote,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: FanakProgression.progressToNext(points),
                        minHeight: 10,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        valueColor: const AlwaysStoppedAnimation(Color(0xFF7AF0BE)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'المستوى $level · $points نقطة'
                      '${toNext == null ? '' : ' · باقي $toNext للمستوى التالي'}',
                      style: const TextStyle(color: Color(0xFFD5EFE3), fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SurfaceCard(
                onTap: onOpenLevels,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.emoji_events_rounded, color: p.amber, size: 26),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'المستويات والمكافآت',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: p.ink,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_left_rounded, color: p.muted),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SurfaceCard(
                key: const Key('pet_shop_entry'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ShopPage(points: GamePoints.shared),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.storefront_rounded, color: p.emerald, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'متجر النقاط: بدّل نقاط الألعاب بأزياء إضافية',
                        style: TextStyle(color: p.ink, fontSize: 13.5),
                      ),
                    ),
                    Icon(Icons.chevron_left_rounded, color: p.muted),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const SectionTitle(
                title: 'خزانة فنك',
                subtitle: 'البس ما فتحته بمستوياتك أو اخلعه',
              ),
              const SizedBox(height: 10),
              ListenableBuilder(
                listenable: FanakOutfit.instance,
                builder: (context, _) => Column(
                  children: [
                    for (final item in FanakOutfit.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _WardrobeRow(
                          level: item,
                          unlocked: level >= item,
                          on: FanakOutfit.instance.isOn(item),
                          onToggle: () => FanakOutfit.instance.toggle(item),
                        ),
                      ),
                    ListenableBuilder(
                      listenable: ShopStore.instance,
                      builder: (context, _) => Column(
                        children: [
                          for (final item in kShopCatalog.where(
                            (i) => i.kind == ShopKind.accessory,
                          ))
                            if (ShopStore.instance.isOwned(item.id))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _ShopWardrobeRow(
                                  item: item,
                                  on: ShopStore.instance.worn.contains(item.id),
                                  onToggle: () =>
                                      ShopStore.instance.toggleWorn(item.id),
                                ),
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
      ],
    );
  }
}

class _WardrobeRow extends StatelessWidget {
  const _WardrobeRow({
    required this.level,
    required this.unlocked,
    required this.on,
    required this.onToggle,
  });

  final int level;
  final bool unlocked;
  final bool on;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = FanakProgression.unlockForLevel(level);
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: unlocked ? p.mintSoft : p.surfaceAlt,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              unlocked ? fanakItemIcon(level) : Icons.lock_outline_rounded,
              color: unlocked ? p.emerald : p.muted,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: unlocked ? p.ink : p.muted,
                  ),
                ),
                Text(
                  unlocked
                      ? (on ? 'يلبسه الآن' : 'مخلوع')
                      : 'يُفتح عند المستوى $level (${FanakProgression.thresholds[level - 1]} نقطة)',
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
              ],
            ),
          ),
          if (unlocked)
            Switch(value: on, onChanged: (_) => onToggle()),
        ],
      ),
    );
  }
}

class _ShopWardrobeRow extends StatelessWidget {
  const _ShopWardrobeRow({
    required this.item,
    required this.on,
    required this.onToggle,
  });

  final ShopItem item;
  final bool on;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      margin: EdgeInsets.zero,
      child: Row(
        children: [
          Icon(Icons.checkroom_rounded, color: p.emerald, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              item.name,
              style: TextStyle(color: p.ink, fontSize: 13.5),
            ),
          ),
          TextButton(
            key: Key('pet_wear_${item.id}'),
            onPressed: onToggle,
            child: Text(on ? 'اخلعه' : 'البسه'),
          ),
        ],
      ),
    );
  }
}
