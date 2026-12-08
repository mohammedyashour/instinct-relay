import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/fanak_wardrobe.dart';
import '../services/game_coins.dart';
import '../services/game_points.dart';
import '../services/shop.dart';
import '../theme/app_theme.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/fox_stage_3d.dart';
import '../widgets/fanak_state.dart';
import '../widgets/ui_kit.dart';
import 'levels_page.dart';
import 'shop_page.dart';

enum _StudioTab { dances, costumes, headAndEyes, propsAndAuras, stages }

/// Fanak's interactive studio page: live preview stage, dances, outfits,
/// accessories, props, auras, stage backdrops, and classic level wardrobe.
/// Size of the hero fox (3D stage and its 2D fallback) on the companion
/// screen. Was 186; the user found the fox too small on his phone.
const double _kFoxStageSize = 250;

class PetPage extends StatefulWidget {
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
  State<PetPage> createState() => _PetPageState();
}

class _PetPageState extends State<PetPage> {
  _StudioTab _tab = _StudioTab.dances;
  FanakMood? _previewMood;
  FanakDance? _previewDance;
  FanakCostume? _previewCostume;
  FanakStageTheme? _previewStage;
  Set<String>? _previewExtras;
  int? _previewLevelUnlock;
  Set<int>? _previewShopIds;
  bool _animateStage = true;
  int _quoteSeed = 0;
  String _statusBanner = '';

  @override
  void initState() {
    super.initState();
    FanakWardrobe.instance.load();
    ShopStore.instance.load();
    GamePoints.shared.load();
    GameCoins.shared.load();
    _quoteSeed = DateTime.now().day;
  }

  bool get _hasPreview =>
      _previewMood != null ||
      _previewDance != null ||
      _previewCostume != null ||
      _previewStage != null ||
      _previewExtras != null ||
      _previewLevelUnlock != null ||
      _previewShopIds != null;

  void _clearPreview() {
    HapticFeedback.selectionClick();
    setState(() {
      _previewMood = null;
      _previewDance = null;
      _previewCostume = null;
      _previewStage = null;
      _previewExtras = null;
      _previewLevelUnlock = null;
      _previewShopIds = null;
      _statusBanner = '';
    });
  }

  void _randomizeLook(int currentLevel) {
    HapticFeedback.mediumImpact();
    final rng = math.Random();
    final dance = kFanakDances[rng.nextInt(kFanakDances.length)].dance;
    final costume = kFanakCostumes[rng.nextInt(kFanakCostumes.length)].costume;
    final stage = kFanakStages[rng.nextInt(kFanakStages.length)].theme;
    final headwear = kFanakAccessories
        .where((e) => e.slot == FanakAccessorySlot.headwear)
        .toList();
    final eyewear = kFanakAccessories
        .where((e) => e.slot == FanakAccessorySlot.eyewear)
        .toList();
    final handheld = kFanakAccessories
        .where((e) => e.slot == FanakAccessorySlot.handheld)
        .toList();
    final auras = kFanakAccessories
        .where((e) => e.slot == FanakAccessorySlot.aura)
        .toList();

    final picked = <String>{
      headwear[rng.nextInt(headwear.length)].id,
      eyewear[rng.nextInt(eyewear.length)].id,
      handheld[rng.nextInt(handheld.length)].id,
      auras[rng.nextInt(auras.length)].id,
    };
    setState(() {
      _previewDance = dance;
      _previewCostume = costume;
      _previewStage = stage;
      _previewExtras = picked;
      _animateStage = true;
      _statusBanner = 'تنسيق عشوائي للمعاينة! جرّب أو احفظ المتاح.';
    });
  }

  Set<String> _effectiveExtras(FanakWardrobe wardrobe) =>
      _previewExtras ??
      {
        ...wardrobe.equippedAccessories,
        ...ShopStore.instance.wornAttachmentIds,
      };

  void _togglePreviewAccessory(String id, FanakWardrobe wardrobe) {
    HapticFeedback.selectionClick();
    final next = Set<String>.from(_effectiveExtras(wardrobe));
    if (!next.remove(id)) {
      final meta = kFanakAccessories.where((e) => e.id == id).firstOrNull;
      if (meta != null && meta.slot != FanakAccessorySlot.aura) {
        next.removeWhere(
          (existing) => kFanakAccessories.any(
            (m) => m.id == existing && m.slot == meta.slot,
          ),
        );
      }
      next.add(id);
    }
    setState(() {
      _previewExtras = next;
    });
  }

  Future<void> _unlockWithGamePoints(
    String id,
    String name,
    int cost,
    VoidCallback onUnlocked,
  ) async {
    final ok = await FanakWardrobe.instance.buyItem(
      id,
      cost,
      GamePoints.shared,
    );
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      onUnlocked();
      setState(() {
        _statusBanner = 'تم فتح «$name» وتجهيزه لفنك!';
      });
    } else {
      setState(() {
        _statusBanner =
            'عملات الألعاب غير كافية ($cost عملة). يمكنك معاينته مجاناً دائماً!';
      });
    }
  }

  Future<void> _applyUnlockedPreviews(int level, FanakWardrobe wardrobe) async {
    HapticFeedback.mediumImpact();
    var appliedCount = 0;

    if (_previewDance != null) {
      final meta = kFanakDances.firstWhere((d) => d.dance == _previewDance);
      if (wardrobe.isItemUnlocked(
        id: meta.id,
        unlockLevel: meta.unlockLevel,
        free: meta.free,
        currentLevel: level,
      )) {
        await wardrobe.setDance(_previewDance!);
        appliedCount++;
      }
    }
    if (_previewCostume != null) {
      final meta = kFanakCostumes.firstWhere(
        (c) => c.costume == _previewCostume,
      );
      if (wardrobe.isItemUnlocked(
        id: meta.id,
        unlockLevel: meta.unlockLevel,
        free: meta.free,
        currentLevel: level,
      )) {
        await wardrobe.setCostume(_previewCostume!);
        appliedCount++;
      }
    }
    if (_previewStage != null) {
      final meta = kFanakStages.firstWhere((s) => s.theme == _previewStage);
      if (wardrobe.isItemUnlocked(
        id: meta.id,
        unlockLevel: meta.unlockLevel,
        free: meta.free,
        currentLevel: level,
      )) {
        await wardrobe.setStage(_previewStage!);
        appliedCount++;
      }
    }
    if (_previewExtras != null) {
      final unlockedExtras = <String>{};
      for (final id in _previewExtras!) {
        final meta = kFanakAccessories.where((a) => a.id == id).firstOrNull;
        if (meta != null &&
            wardrobe.isItemUnlocked(
              id: meta.id,
              unlockLevel: meta.unlockLevel,
              free: meta.free,
              currentLevel: level,
            )) {
          unlockedExtras.add(id);
        }
      }
      await wardrobe.applyPreview(previewAccessories: unlockedExtras);
      appliedCount++;
    }

    if (!mounted) return;
    setState(() {
      _previewDance = null;
      _previewCostume = null;
      _previewStage = null;
      _previewExtras = null;
      _previewLevelUnlock = null;
      _previewShopIds = null;
      _previewMood = null;
      _statusBanner = appliedCount > 0
          ? 'تم اعتماد العناصر المفتوحة بنجاح!'
          : 'العناصر المعاينة لا تزال مقفلة، افتحها بالمستوى أو عملات الألعاب.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Unified wallet: the Phoenix level advances from every point
    // ever earned (games + habits + prayer), not just dashboard points.
    final points = GamePoints.shared.lifetime;
    final level = FanakProgression.levelOf(points);
    final baseMood = fanakMoodFor(widget.data);
    final mood = _previewMood ?? baseMood;
    final toNext = FanakProgression.pointsToNext(points);
    final quote = FanakProgression.quote(mood, _quoteSeed);

    final bgGradient = p.isDark
        ? const [Color(0xFF0A241D), Color(0xFF0B1613), Color(0xFF0A110E)]
        : const [Color(0xFFCDEEE0), Color(0xFFE7F7F0), Color(0xFFF6FBF9)];

    return ListenableBuilder(
      listenable: Listenable.merge([
        FanakWardrobe.instance,
        FanakOutfit.instance,
        ShopStore.instance,
        GamePoints.shared,
        GameCoins.shared,
      ]),
      builder: (context, _) {
        final wardrobe = FanakWardrobe.instance;
        final shop = ShopStore.instance;
        final activeDance = _previewDance ?? wardrobe.dance;
        final activeCostume = _previewCostume ?? wardrobe.costume;
        final activeStage = _previewStage ?? wardrobe.stage;
        final activeExtras = _effectiveExtras(wardrobe);
        final shownLevel = _previewLevelUnlock ?? level;
        final shownOutfit = _previewLevelUnlock != null
            ? {for (var k = 2; k <= _previewLevelUnlock!; k++) k}
            : FanakOutfit.instance.worn(level);
        final shownShopIds = _previewShopIds ?? shop.wornPainterIds;

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: bgGradient,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MintBackdropPainter(isDark: p.isDark),
                  ),
                ),
              ),
              Column(
                children: [
                  _buildHeader(context, level, p),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                      children: [
                        _buildHeroStage(
                          context: context,
                          p: p,
                          points: points,
                          level: level,
                          shownLevel: shownLevel,
                          toNext: toNext,
                          mood: mood,
                          quote: quote,
                          activeDance: activeDance,
                          activeCostume: activeCostume,
                          activeStage: activeStage,
                          activeExtras: activeExtras,
                          shownOutfit: shownOutfit,
                          shownShopIds: shownShopIds,
                          wardrobe: wardrobe,
                        ),
                        if (_hasPreview) ...[
                          const SizedBox(height: 10),
                          _buildPreviewBanner(
                            p: p,
                            level: level,
                            wardrobe: wardrobe,
                          ),
                        ],
                        if (_statusBanner.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: p.emerald.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  color: p.emerald,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _statusBanner,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _statusBanner = ''),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: SurfaceCard(
                                onTap: widget.onOpenLevels,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.emoji_events_rounded,
                                      color: p.amber,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'المستويات والمكافآت',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: p.ink,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_left_rounded,
                                      color: p.muted,
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SurfaceCard(
                                key: const Key('pet_shop_entry'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        ShopPage(points: GamePoints.shared),
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.storefront_rounded,
                                      color: p.emerald,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'متجر العملات',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: p.ink,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_left_rounded,
                                      color: p.muted,
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const SectionTitle(
                          title: 'استوديو الأزياء والرقصات',
                          subtitle: 'جرّب وعاين أي زي أو رقصة أو إكسسوار فوراً',
                        ),
                        const SizedBox(height: 10),
                        _buildCategoryTabs(p),
                        const SizedBox(height: 12),
                        _buildStudioContent(
                          p: p,
                          level: level,
                          points: points,
                          wardrobe: wardrobe,
                          activeDance: activeDance,
                          activeCostume: activeCostume,
                          activeStage: activeStage,
                          activeExtras: activeExtras,
                        ),
                        const SizedBox(height: 20),
                        const SectionTitle(
                          title: 'خزانة فنك',
                          subtitle: 'البس ما فتحته بمستوياتك أو عاين المستويات',
                        ),
                        const SizedBox(height: 10),
                        for (final item in FanakOutfit.items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _WardrobeRow(
                              level: item,
                              unlocked: level >= item,
                              on: FanakOutfit.instance.isOn(item),
                              previewing: _previewLevelUnlock == item,
                              onToggle: () => FanakOutfit.instance.toggle(item),
                              onPreview: () => setState(() {
                                _previewLevelUnlock =
                                    _previewLevelUnlock == item ? null : item;
                              }),
                            ),
                          ),
                        for (final item in kShopCatalog.where(
                          (i) => i.kind == ShopKind.accessory,
                        ))
                          if (shop.isOwned(item.id))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _ShopWardrobeRow(
                                item: item,
                                on: shop.worn.contains(item.id),
                                onToggle: () => shop.toggleWorn(item.id),
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, int level, RelayPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
      child: Row(
        children: [
          RoundBackButton(onTap: widget.onBack),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'فنك',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                    height: 1.1,
                  ),
                ),
                Text(
                  '${FanakProgression.titleForLevel(level)} · ${FanakProgression.stageForLevel(level)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.muted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.sports_esports_rounded,
                  size: 16,
                  color: Color(0xFFF5B727),
                ),
                const SizedBox(width: 5),
                Text(
                  '${GameCoins.shared.balance}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStage({
    required BuildContext context,
    required RelayPalette p,
    required int points,
    required int level,
    required int shownLevel,
    required int? toNext,
    required FanakMood mood,
    required String quote,
    required FanakDance activeDance,
    required FanakCostume activeCostume,
    required FanakStageTheme activeStage,
    required Set<String> activeExtras,
    required Set<int> shownOutfit,
    required Set<int> shownShopIds,
    required FanakWardrobe wardrobe,
  }) {
    final stageMeta = kFanakStages.firstWhere(
      (s) => s.theme == activeStage,
      orElse: () => kFanakStages.first,
    );
    final danceMeta = kFanakDances.firstWhere(
      (d) => d.dance == activeDance,
      orElse: () => kFanakDances.first,
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: stageMeta.colors,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: stageMeta.colors.first.withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _StageDecorPainter(theme: activeStage),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Color(0xFFFCD34D),
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'المستوى $shownLevel',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _StageIconPill(
                            icon: _animateStage
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            label: danceMeta.name,
                            onTap: () =>
                                setState(() => _animateStage = !_animateStage),
                          ),
                          const SizedBox(width: 6),
                          _StageIconPill(
                            icon: Icons.auto_fix_high_rounded,
                            label: 'فاجئني',
                            onTap: () => _randomizeLook(level),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _quoteSeed++;
                        _previewMood = FanakMood.cheer;
                      });
                    },
                    child: FoxStage3D(
                      size: _kFoxStageSize,
                      dance: activeDance,
                      mood: mood,
                      animate: _animateStage,
                      attachmentIds: activeExtras,
                      outfit: activeCostume.name,
                      fallback: FanakMascot(
                        points: points,
                        mood: mood,
                        size: _kFoxStageSize,
                        animate: _animateStage,
                        soundEffects: true,
                        dance: activeDance,
                        costume: activeCostume,
                        extraAccessories: activeExtras,
                        overrideLevel: shownLevel,
                        overrideOutfit: shownOutfit,
                        overrideShopWorn: shownShopIds,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Mood selector chips
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _MoodChip(
                        label: '😊 مبسوط',
                        active: mood == FanakMood.happy,
                        onTap: () =>
                            setState(() => _previewMood = FanakMood.happy),
                      ),
                      _MoodChip(
                        label: '🥳 متحمس',
                        active: mood == FanakMood.cheer,
                        onTap: () =>
                            setState(() => _previewMood = FanakMood.cheer),
                      ),
                      _MoodChip(
                        label: '😴 نعسان',
                        active: mood == FanakMood.sleepy,
                        onTap: () =>
                            setState(() => _previewMood = FanakMood.sleepy),
                      ),
                      _MoodChip(
                        label: '😢 حزين',
                        active: mood == FanakMood.sad,
                        onTap: () =>
                            setState(() => _previewMood = FanakMood.sad),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      quote,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: FanakProgression.progressToNext(points),
                      minHeight: 9,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      valueColor: const AlwaysStoppedAnimation(
                        Color(0xFF7AF0BE),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'المستوى $level · ${GamePoints.shared.total} نقطة'
                    '${toNext == null ? '' : ' · باقي $toNext للمستوى التالي'}',
                    style: const TextStyle(
                      color: Color(0xFFE4F6EE),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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

  Widget _buildPreviewBanner({
    required RelayPalette p,
    required int level,
    required FanakWardrobe wardrobe,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: p.amberSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.amber.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(Icons.visibility_rounded, color: p.amber, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'وضع المعاينة الحية',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
                Text(
                  'تشاهد مظهراً تجريبياً دون تعديل خزانتك بعد',
                  style: TextStyle(fontSize: 11, color: p.muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _clearPreview,
            child: Text(
              'إلغاء',
              style: TextStyle(color: p.muted, fontWeight: FontWeight.w700),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.emerald,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
            ),
            onPressed: () => _applyUnlockedPreviews(level, wardrobe),
            child: const Text(
              'اعتماد',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabs(RelayPalette p) {
    const tabs = [
      (_StudioTab.dances, 'الرقصات', '🕺'),
      (_StudioTab.costumes, 'الأزياء', '🧥'),
      (_StudioTab.headAndEyes, 'الرأس والعيون', '👑'),
      (_StudioTab.propsAndAuras, 'أغراض ومؤثرات', '🪄'),
      (_StudioTab.stages, 'الخلفيات', '🌿'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final t in tabs)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _tab = t.$1);
                },
                child: AnimatedContainer(
                  duration: RelayMotion.fast,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: _tab == t.$1 ? p.emerald : p.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _tab == t.$1 ? p.emerald : p.line,
                    ),
                    boxShadow: _tab == t.$1
                        ? [
                            BoxShadow(
                              color: p.emerald.withValues(alpha: 0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(t.$3, style: const TextStyle(fontSize: 15)),
                      const SizedBox(width: 6),
                      Text(
                        t.$2,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _tab == t.$1 ? Colors.white : p.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStudioContent({
    required RelayPalette p,
    required int level,
    required int points,
    required FanakWardrobe wardrobe,
    required FanakDance activeDance,
    required FanakCostume activeCostume,
    required FanakStageTheme activeStage,
    required Set<String> activeExtras,
  }) {
    switch (_tab) {
      case _StudioTab.dances:
        return Column(
          children: [
            for (final d in kFanakDances)
              _buildStudioCard(
                p: p,
                title: d.name,
                subtitle: d.subtitle,
                previewWidget: FanakMascot(
                  points: points,
                  size: 46,
                  animate: activeDance == d.dance,
                  dance: d.dance,
                  costume: activeCostume,
                  extraAccessories: const {},
                ),
                emoji: d.emoji,
                accent: p.emerald,
                unlocked: wardrobe.isItemUnlocked(
                  id: d.id,
                  unlockLevel: d.unlockLevel,
                  free: d.free,
                  currentLevel: level,
                ),
                equipped: wardrobe.dance == d.dance,
                previewing: _previewDance == d.dance,
                unlockLevel: d.unlockLevel,
                pointsCost: d.pointsCost,
                free: d.free,
                onPreview: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _animateStage = true;
                    _previewDance = _previewDance == d.dance ? null : d.dance;
                  });
                },
                onAction: () {
                  HapticFeedback.selectionClick();
                  wardrobe.setDance(d.dance);
                  setState(() {
                    _animateStage = true;
                    if (_previewDance == d.dance) _previewDance = null;
                  });
                },
                onBuy: () => _unlockWithGamePoints(
                  d.id,
                  d.name,
                  d.pointsCost,
                  () => wardrobe.setDance(d.dance),
                ),
                equipLabel: 'تشغيل',
                equippedLabel: 'نشطة',
              ),
          ],
        );

      case _StudioTab.costumes:
        return Column(
          children: [
            for (final c in kFanakCostumes)
              _buildStudioCard(
                p: p,
                title: c.name,
                subtitle: c.subtitle,
                previewWidget: FanakMascot(
                  points: points,
                  size: 46,
                  animate: false,
                  costume: c.costume,
                  overrideLevel: 1,
                  overrideOutfit: const {},
                  overrideShopWorn: const {},
                  extraAccessories: const {},
                ),
                emoji: c.emoji,
                accent: c.accent,
                unlocked: wardrobe.isItemUnlocked(
                  id: c.id,
                  unlockLevel: c.unlockLevel,
                  free: c.free,
                  currentLevel: level,
                ),
                equipped: wardrobe.costume == c.costume,
                previewing: _previewCostume == c.costume,
                unlockLevel: c.unlockLevel,
                pointsCost: c.pointsCost,
                free: c.free,
                onPreview: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _previewCostume = _previewCostume == c.costume
                        ? null
                        : c.costume;
                  });
                },
                onAction: () {
                  HapticFeedback.selectionClick();
                  wardrobe.setCostume(c.costume);
                  if (_previewCostume == c.costume) {
                    setState(() => _previewCostume = null);
                  }
                },
                onBuy: () => _unlockWithGamePoints(
                  c.id,
                  c.name,
                  c.pointsCost,
                  () => wardrobe.setCostume(c.costume),
                ),
                equipLabel: 'ارتداء',
                equippedLabel: 'مُرتدى',
              ),
          ],
        );

      case _StudioTab.headAndEyes:
        final list = kFanakAccessories
            .where(
              (e) =>
                  e.slot == FanakAccessorySlot.headwear ||
                  e.slot == FanakAccessorySlot.eyewear,
            )
            .toList();
        return Column(
          children: [
            for (final item in list)
              _buildAccessoryCard(
                p: p,
                item: item,
                level: level,
                points: points,
                wardrobe: wardrobe,
                activeExtras: activeExtras,
              ),
          ],
        );

      case _StudioTab.propsAndAuras:
        final list = kFanakAccessories
            .where(
              (e) =>
                  e.slot == FanakAccessorySlot.handheld ||
                  e.slot == FanakAccessorySlot.aura,
            )
            .toList();
        return Column(
          children: [
            for (final item in list)
              _buildAccessoryCard(
                p: p,
                item: item,
                level: level,
                points: points,
                wardrobe: wardrobe,
                activeExtras: activeExtras,
              ),
          ],
        );

      case _StudioTab.stages:
        return Column(
          children: [
            for (final s in kFanakStages)
              _buildStudioCard(
                p: p,
                title: s.name,
                subtitle: s.subtitle,
                previewWidget: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: s.colors,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Center(
                    child: Text(s.emoji, style: const TextStyle(fontSize: 20)),
                  ),
                ),
                emoji: s.emoji,
                accent: s.colors.first,
                unlocked: wardrobe.isItemUnlocked(
                  id: s.id,
                  unlockLevel: s.unlockLevel,
                  free: s.free,
                  currentLevel: level,
                ),
                equipped: wardrobe.stage == s.theme,
                previewing: _previewStage == s.theme,
                unlockLevel: s.unlockLevel,
                pointsCost: s.pointsCost,
                free: s.free,
                onPreview: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _previewStage = _previewStage == s.theme ? null : s.theme;
                  });
                },
                onAction: () {
                  HapticFeedback.selectionClick();
                  wardrobe.setStage(s.theme);
                  if (_previewStage == s.theme) {
                    setState(() => _previewStage = null);
                  }
                },
                onBuy: () => _unlockWithGamePoints(
                  s.id,
                  s.name,
                  s.pointsCost,
                  () => wardrobe.setStage(s.theme),
                ),
                equipLabel: 'تطبيق',
                equippedLabel: 'نشطة',
              ),
          ],
        );
    }
  }

  Widget _buildAccessoryCard({
    required RelayPalette p,
    required FanakAccessoryMeta item,
    required int level,
    required int points,
    required FanakWardrobe wardrobe,
    required Set<String> activeExtras,
  }) {
    final unlocked = wardrobe.isItemUnlocked(
      id: item.id,
      unlockLevel: item.unlockLevel,
      free: item.free,
      currentLevel: level,
    );
    final equipped = wardrobe.equippedAccessories.contains(item.id);
    final previewing = _previewExtras != null && activeExtras.contains(item.id);

    return _buildStudioCard(
      p: p,
      title: item.name,
      subtitle: item.subtitle,
      previewWidget: FanakMascot(
        points: points,
        size: 46,
        animate: false,
        overrideLevel: 1,
        overrideOutfit: const {},
        overrideShopWorn: const {},
        costume: FanakCostume.none,
        extraAccessories: {item.id},
      ),
      emoji: item.emoji,
      accent: item.accent,
      unlocked: unlocked,
      equipped: equipped,
      previewing: previewing,
      unlockLevel: item.unlockLevel,
      pointsCost: item.pointsCost,
      free: item.free,
      onPreview: () => _togglePreviewAccessory(item.id, wardrobe),
      onAction: () {
        HapticFeedback.selectionClick();
        wardrobe.toggleAccessory(item.id);
      },
      onBuy: () => _unlockWithGamePoints(
        item.id,
        item.name,
        item.pointsCost,
        () => wardrobe.toggleAccessory(item.id),
      ),
      equipLabel: 'ارتداء',
      equippedLabel: 'مُرتدى (خلع)',
    );
  }

  Widget _buildStudioCard({
    required RelayPalette p,
    required String title,
    required String subtitle,
    required Widget previewWidget,
    required String emoji,
    required Color accent,
    required bool unlocked,
    required bool equipped,
    required bool previewing,
    required int unlockLevel,
    required int pointsCost,
    required bool free,
    required VoidCallback onPreview,
    required VoidCallback onAction,
    required VoidCallback onBuy,
    required String equipLabel,
    required String equippedLabel,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: previewing
            ? p.amberSoft
            : equipped
            ? (p.isDark ? p.mintSoft : const Color(0xFFE7F7EF))
            : p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: previewing
              ? p.amber
              : equipped
              ? p.emerald.withValues(alpha: 0.65)
              : p.line,
          width: (previewing || equipped) ? 1.4 : 1,
        ),
        boxShadow: p.isDark ? null : RelayStyle.softShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: p.isDark ? 0.2 : 0.11),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Center(child: previewWidget),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  unlocked
                      ? (free ? 'متاح مجاناً' : 'مفتوح ✓')
                      : 'المستوى $unlockLevel${pointsCost > 0 ? ' أو $pointsCost عملة ألعاب' : ''}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: unlocked ? p.emerald : p.amber,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: onPreview,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: previewing ? p.amber : p.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    previewing ? 'يُعاين' : 'معاينة',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: previewing ? Colors.white : p.emerald,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              if (unlocked)
                GestureDetector(
                  onTap: onAction,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: equipped ? p.emerald : p.mintSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      equipped ? equippedLabel : equipLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: equipped ? Colors.white : p.emerald,
                      ),
                    ),
                  ),
                )
              else if (pointsCost > 0)
                GestureDetector(
                  onTap: onBuy,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.emerald,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'فتح $pointsCost ⭐',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: active ? const Color(0xFF0A4D3C) : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _StageIconPill extends StatelessWidget {
  const _StageIconPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 15),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WardrobeRow extends StatelessWidget {
  const _WardrobeRow({
    required this.level,
    required this.unlocked,
    required this.on,
    required this.previewing,
    required this.onToggle,
    required this.onPreview,
  });

  final int level;
  final bool unlocked;
  final bool on;
  final bool previewing;
  final VoidCallback onToggle;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = FanakProgression.unlockForLevel(level);
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: previewing ? p.amberSoft : null,
      borderColor: previewing ? p.amber : null,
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
          GestureDetector(
            onTap: onPreview,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: previewing ? p.amber : p.surfaceAlt,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                previewing ? 'يُعاين' : 'معاينة',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: previewing ? Colors.white : p.emerald,
                ),
              ),
            ),
          ),
          if (unlocked) ...[
            const SizedBox(width: 6),
            Switch(value: on, onChanged: (_) => onToggle()),
          ],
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

class _MintBackdropPainter extends CustomPainter {
  _MintBackdropPainter({required this.isDark});
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final leaf = Paint()
      ..color = (isDark ? const Color(0xFF1F6E56) : const Color(0xFF6BC9A3))
          .withValues(alpha: isDark ? 0.14 : 0.18)
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.translate(-24, 34);
    canvas.rotate(0.45);
    canvas.drawOval(const Rect.fromLTWH(0, 0, 90, 40), leaf);
    canvas.restore();

    canvas.save();
    canvas.translate(size.width - 70, 12);
    canvas.rotate(-0.4);
    canvas.drawOval(const Rect.fromLTWH(0, 0, 100, 44), leaf);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MintBackdropPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _StageDecorPainter extends CustomPainter {
  _StageDecorPainter({required this.theme});
  final FanakStageTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final soft = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    switch (theme) {
      case FanakStageTheme.mint:
        canvas.drawCircle(Offset(size.width * 0.12, 36), 44, soft);
        canvas.drawCircle(
          Offset(size.width * 0.88, size.height - 30),
          60,
          soft,
        );
      case FanakStageTheme.desert:
        final dune = Path()
          ..moveTo(0, size.height)
          ..quadraticBezierTo(
            size.width * 0.35,
            size.height - 54,
            size.width * 0.7,
            size.height - 22,
          )
          ..quadraticBezierTo(
            size.width * 0.88,
            size.height - 8,
            size.width,
            size.height - 32,
          )
          ..lineTo(size.width, size.height)
          ..close();
        canvas.drawPath(dune, soft);
      case FanakStageTheme.sky:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(16, 26, 78, 28),
            const Radius.circular(14),
          ),
          soft,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(size.width - 96, 56, 74, 24),
            const Radius.circular(12),
          ),
          soft,
        );
      case FanakStageTheme.night:
        final star = Paint()..color = Colors.white.withValues(alpha: 0.5);
        for (final pt in [
          Offset(size.width * 0.16, 40),
          Offset(size.width * 0.82, 50),
          Offset(size.width * 0.25, 110),
          Offset(size.width * 0.74, 128),
        ]) {
          canvas.drawCircle(pt, 2.2, star);
        }
      case FanakStageTheme.party:
        final confetti = Paint()
          ..color = const Color(0xFFFCD34D).withValues(alpha: 0.35);
        for (final pt in [
          Offset(size.width * 0.18, 44),
          Offset(size.width * 0.84, 60),
          Offset(size.width * 0.24, 150),
          Offset(size.width * 0.76, 140),
        ]) {
          canvas.drawCircle(pt, 4, confetti);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _StageDecorPainter oldDelegate) =>
      oldDelegate.theme != theme;
}
