import 'dart:math' as math;

import 'game_coins.dart';
import 'shop.dart';

/// Box opening: pure timeline + config. Every number marked PLACEHOLDER is a
/// product decision still open with the user; change it here only.

/// Which 3D box shows for which chest tier. Tiers not listed use [kBoxDefault].
/// bag, capsule and fanous GLBs are shipped but intentionally unlinked.
const kBoxAssetForTier = <String, String>{
  'chest_surprise': 'assets/models/item_box_surprise.glb',
  'chest_treasure': 'assets/models/item_box_treasure.glb',
};
const kBoxDefault = 'assets/models/item_box_surprise.glb';

String boxAssetForTier(String tierId) =>
    kBoxAssetForTier[tierId] ?? kBoxDefault;

/// Node names inside every box GLB.
abstract final class BoxNodes {
  static const body = 'body';
  static const lid = 'lid';
  static const gift = 'gift';
  static const glow = 'glow';
  static const openClip = 'open';
}

/// Sound cue ids = file names in assets/sounds (without extension).
enum BoxCue {
  tap('box_tap'),
  rattle('box_rattle_loop'),
  burst('box_burst_shimmer'),
  pop('box_pop'),
  whoosh('card_whoosh'),
  revealEveryday('box_reveal_everyday'),
  revealPremium('box_reveal_premium'),
  idle('box_idle_twinkle');

  const BoxCue(this.file);
  final String file;
  String get asset => 'sounds/$file.wav';
}

enum BoxPhase { idle, rattle, opening, reveal }

/// Timeline in milliseconds from the tap. PLACEHOLDER durations except
/// [clipLidPopMs], which comes from the open clip's lid keys (0.42-0.5s).
abstract final class BoxTimings {
  static const rattleMs = 900;

  /// The `open` clip starts right after the rattle.
  static const openingAt = rattleMs;

  /// Lid keys in the clip start ~0.5s in: the visible pop. Burst sound,
  /// haptic and glow are tied to THIS moment, not to the clip start.
  static const clipLidPopMs = 500;
  static const burstAt = openingAt + clipLidPopMs;

  /// Glow strength in the 2D fallback is back to 0 this long after the burst.
  /// In 3D the clip scales the glow itself (ends ~clip 1.45s), so the glow
  /// node is never hidden early in code.
  static const glowFadeMs = 1000;

  /// Card shows at clip 1.8s of the 2.2s clip.
  static const revealAt = openingAt + 1800;
}

BoxPhase boxPhaseAt(int? msSinceTap) {
  if (msSinceTap == null || msSinceTap < 0) return BoxPhase.idle;
  if (msSinceTap < BoxTimings.openingAt) return BoxPhase.rattle;
  if (msSinceTap < BoxTimings.revealAt) return BoxPhase.opening;
  return BoxPhase.reveal;
}

/// Glow strength 0..1: 0 before the burst, quick rise to 1, then eased down to
/// exactly 0 at burst + [BoxTimings.glowFadeMs].
double glowAt(int? msSinceTap) {
  if (msSinceTap == null) return 0;
  final t = msSinceTap - BoxTimings.burstAt;
  if (t < 0 || t >= BoxTimings.glowFadeMs) return 0;
  const rise = 120;
  if (t < rise) return t / rise;
  final k = (t - rise) / (BoxTimings.glowFadeMs - rise);
  return 1 - k * k * (3 - 2 * k); // smoothstep down
}

/// Sideways shake angle (radians) while rattling; grows then settles.
double rattleAngleAt(int ms, {int extraTaps = 0}) {
  if (ms < 0 || ms >= BoxTimings.rattleMs) return 0;
  final k = ms / BoxTimings.rattleMs;
  final amp = (0.05 + 0.10 * k) * (1 + 0.15 * math.min(extraTaps, 4));
  return math.sin(ms / 1000 * 2 * math.pi * 11) * amp;
}

/// The cues that should fire as the timeline crosses [fromMs] -> [toMs].
List<BoxCue> cuesBetween(int fromMs, int toMs, {required bool premium}) {
  final out = <BoxCue>[];
  bool crossed(int at) => fromMs < at && toMs >= at;
  if (fromMs < 0 && toMs >= 0) {
    out
      ..add(BoxCue.tap)
      ..add(BoxCue.rattle);
  }
  if (crossed(BoxTimings.burstAt)) {
    out
      ..add(BoxCue.burst)
      ..add(BoxCue.pop);
  }
  if (crossed(BoxTimings.burstAt + 300)) out.add(BoxCue.whoosh);
  if (crossed(BoxTimings.revealAt)) {
    out.add(premium ? BoxCue.revealPremium : BoxCue.revealEveryday);
  }
  return out;
}

/// PLACEHOLDER thresholds for non-outfit prizes (outfits use their price).
abstract final class RewardRarityConfig {
  static const coinsRareFrom = 250;
  static const coinsLegendaryFrom = 450;
  static const discountLegendaryFrom = 50; // percent
}

ItemRarity rewardRarity(ChestReward r) {
  switch (r.kind) {
    case ChestRewardKind.outfit:
      return rarityForPrice(r.item!.price);
    case ChestRewardKind.points:
      final p = r.points;
      return p >= RewardRarityConfig.coinsLegendaryFrom
          ? ItemRarity.legendary
          : p >= RewardRarityConfig.coinsRareFrom
          ? ItemRarity.rare
          : ItemRarity.common;
    case ChestRewardKind.discount:
      return r.discountPct >= RewardRarityConfig.discountLegendaryFrom
          ? ItemRarity.legendary
          : ItemRarity.rare;
  }
}

/// Premium reveal sound for epic and legendary; everyday for the rest.
bool isPremiumReveal(ItemRarity r) =>
    r == ItemRarity.legendary || r == ItemRarity.epic;
