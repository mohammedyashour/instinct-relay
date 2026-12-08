import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/box_sequence.dart';
import '../services/game_coins.dart';
import '../services/game_points.dart';
import '../services/shop.dart';
import '../widgets/chest_open_sequence.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/shop_item_icon.dart';
import 'games/memory_page.dart';

/// Points shop: spend points from the ONE shared wallet (games + habits +
/// prayer) on mascot accessories, mystery chests and game unlocks.
/// Playful sky-and-clouds look. No real money, ever.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key, required this.points});

  final GamePoints points;

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  String _note = '';

  static const _ink = Color(0xFF3A3A3A);
  static const _green = Color(0xFF4CAF50);
  static const _greenDark = Color(0xFF2E7D32);
  static const _grey = Color(0xFF9E9E9E);
  static const _orange = Color(0xFFFF9F45);

  @override
  void initState() {
    super.initState();
    ShopStore.instance.load();
    widget.points.load();
  }

  Future<bool> _buy(ShopItem item) async {
    final ok = await ShopStore.instance.buy(item, widget.points);
    setState(() {
      _note = ok
          ? 'مبروك! اشتريت ${item.name}'
          : 'رصيدك ما بيكفي. العب واجمع عملات أكثر';
    });
    return ok;
  }

  Future<void> _openChest(ChestTier tier) async {
    final reward = await ShopStore.instance.buyChest(tier, widget.points);
    if (!mounted) return;
    if (reward == null) {
      setState(() {
        _note = 'رصيدك ما بيكفي للصندوق. العب واجمع عملات أكثر';
      });
      return;
    }
    setState(() => _note = '');
    await showChestReveal(context, tier, reward);
  }

  Future<void> _preview(ShopStore shop, ShopItem item) async {
    HapticFeedback.selectionClick();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _ItemPreviewDialog(
        item: item,
        shop: shop,
        balance: GameCoins.shared.balance,
        onBuy: () async {
          final ok = await _buy(item);
          if (ok && dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = ShopStore.instance;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'متجر العملات',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4AA3DF), Color(0xFF9FD8F6), Color(0xFFDFF3FF)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const _Clouds(),
              AnimatedBuilder(
                animation: Listenable.merge([
                  shop,
                  widget.points,
                  GameCoins.shared,
                ]),
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
                  children: [
                    _header(shop),
                    if (_note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _note,
                          key: const Key('shop_note'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            shadows: [
                              Shadow(color: Colors.black26, blurRadius: 2),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    _sectionTitle('صناديق المفاجآت 🎁'),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final tier in kChestCatalog) ...[
                          if (tier != kChestCatalog.first)
                            const SizedBox(width: 10),
                          Expanded(child: _chestCard(tier)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _sectionTitle('أزياء فنك 🦊'),
                    const SizedBox(height: 8),
                    for (final item in kShopCatalog.where(
                      (i) => i.kind == ShopKind.accessory,
                    ))
                      _itemCard(shop, item),
                    const SizedBox(height: 14),
                    _sectionTitle('ألعاب 🎮'),
                    const SizedBox(height: 8),
                    for (final item in kShopCatalog.where(
                      (i) => i.kind == ShopKind.game,
                    ))
                      _itemCard(shop, item),
                    const SizedBox(height: 12),
                    const Text(
                      'كل المشتريات بعملات التطبيق فقط. لا يوجد شراء بمال حقيقي أبداً.',
                      key: Key('shop_no_money'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(ShopStore shop) {
    return Column(
      children: [
        const FanakMascot(size: 72),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFE9B8), Color(0xFFFFC93C), Color(0xFFFFB02E)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              const _GlossyDot(color: Color(0xFFFFF3D6), size: 44, child: '🪙'),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'رصيدك الحالي',
                      style: TextStyle(
                        color: Color(0xFF7A4A00),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${GameCoins.shared.balance} عملة',
                      key: const Key('shop_balance'),
                      style: const TextStyle(
                        color: Color(0xFF5A3600),
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const Text('⭐', style: TextStyle(fontSize: 26)),
            ],
          ),
        ),
        if (shop.discountPct > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              key: const Key('shop_discount_banner'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _orange,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                '🏷️ عندك خصم ${shop.discountPct}% على مشتريتك الجاية!',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: const TextStyle(
      color: Colors.white,
      fontSize: 15.5,
      fontWeight: FontWeight.w900,
      shadows: [Shadow(color: Colors.black26, blurRadius: 2)],
    ),
  );

  Widget _chestCard(ChestTier tier) {
    final affordable = GameCoins.shared.balance >= tier.price;
    return Container(
      key: Key('shop_chest_${tier.id}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Text(tier.emoji, style: const TextStyle(fontSize: 34)),
          const SizedBox(height: 4),
          Text(
            tier.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tier.oddsText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF6B6B6B),
              fontSize: 10.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          _priceBall(tier.price),
          const SizedBox(height: 8),
          FilledButton(
            key: Key('shop_chest_buy_${tier.id}'),
            style: FilledButton.styleFrom(
              backgroundColor: affordable ? _green : _grey,
              elevation: affordable ? 3 : 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              minimumSize: Size.zero,
            ),
            onPressed: () => _openChest(tier),
            child: const Text('افتح!', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _priceBall(int price) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      gradient: const RadialGradient(
        center: Alignment(-0.35, -0.4),
        radius: 1.0,
        colors: [Color(0xFFFFE9B8), Color(0xFFFFC93C), Color(0xFFFF9F45)],
        stops: [0.0, 0.45, 1.0],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
      ],
    ),
    child: Text(
      '$price عملة',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12.5,
        fontWeight: FontWeight.w900,
        shadows: [Shadow(color: Colors.black26, blurRadius: 2)],
      ),
    ),
  );

  Widget _rarityBadge(ItemRarity r, String id) {
    final c = switch (r) {
      ItemRarity.common => const Color(0xFF78909C),
      ItemRarity.rare => const Color(0xFF1E88E5),
      ItemRarity.epic => const Color(0xFF8E44AD),
      ItemRarity.legendary => const Color(0xFFF59E0B),
    };
    return Container(
      key: Key('shop_rarity_$id'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.6)),
      ),
      child: Text(
        rarityLabelAr(r),
        style: TextStyle(color: c, fontSize: 10.5, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _itemCard(ShopStore shop, ShopItem item) {
    final owned = shop.isOwned(item.id);
    final wornOn = shop.worn.contains(item.id);
    final discounted = !owned && shop.discountPct > 0;
    final price = shop.priceFor(item);
    final affordable = GameCoins.shared.balance >= price;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        elevation: 2,
        shadowColor: Colors.black26,
        child: InkWell(
          key: Key('shop_item_${item.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: () => _preview(shop, item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                ShopItemIcon(itemId: item.id, size: 48),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Wrap (not Row): a long name plus the rarity badge
                      // wraps instead of overflowing on narrow phones.
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (item.kind == ShopKind.accessory)
                            _rarityBadge(item.rarity, item.id),
                        ],
                      ),
                      const SizedBox(height: 2),
                      if (owned)
                        const Text(
                          'عندك ياه · اضغط للمعاينة',
                          style: TextStyle(
                            color: Color(0xFF6B6B6B),
                            fontSize: 12,
                          ),
                        )
                      else if (discounted)
                        Text(
                          '${item.price} ← $price عملة بخصمك!',
                          style: const TextStyle(
                            color: Color(0xFFE53935),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      else
                        Text(
                          '$price عملة · اضغط للمعاينة',
                          style: const TextStyle(
                            color: Color(0xFF6B6B6B),
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!owned)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: affordable
                              ? const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [_green, _greenDark],
                                )
                              : null,
                          color: affordable ? null : _grey,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: affordable
                              ? const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 6,
                                    offset: Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: Key('shop_buy_${item.id}'),
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => _buy(item),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              child: Text(
                                'اشتري · $price 🪙',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!affordable)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'باقي ${price - GameCoins.shared.balance}',
                            style: const TextStyle(
                              color: Color(0xFFE53935),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  )
                else if (item.kind == ShopKind.accessory)
                  TextButton(
                    key: Key('shop_wear_${item.id}'),
                    onPressed: () => shop.toggleWorn(item.id),
                    child: Text(wornOn ? 'اخلعه' : 'البسه'),
                  )
                else
                  TextButton(
                    key: Key('shop_play_${item.id}'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MemoryPage(points: widget.points),
                      ),
                    ),
                    child: const Text('العب'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Item preview: see Fanak wearing the accessory before buying.
class _ItemPreviewDialog extends StatelessWidget {
  const _ItemPreviewDialog({
    required this.item,
    required this.shop,
    required this.balance,
    required this.onBuy,
  });

  final ShopItem item;
  final ShopStore shop;
  final int balance;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final owned = shop.isOwned(item.id);
    final price = shop.priceFor(item);
    final affordable = balance >= price;
    final painter = kShopAccessoryPainterIds[item.id];
    return AlertDialog(
      key: const Key('shop_preview_dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        item.name,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFEAF6FF), Color(0xFFD2EBFB)],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: painter != null
                  ? FanakMascot(
                      size: 140,
                      mood: FanakMood.cheer,
                      overrideLevel: 6,
                      overrideShopWorn: {painter},
                    )
                  : const Text('🎮', style: TextStyle(fontSize: 64)),
            ),
          ),
          const SizedBox(height: 10),
          if (!owned) ...[
            Text(
              'السعر: $price عملة',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              affordable
                  ? 'رصيدك يكفي ✅'
                  : 'باقي ${price - balance} عملة لتقدر تشتريه',
              key: const Key('shop_preview_state'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: affordable
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFFE53935),
              ),
            ),
          ] else
            const Text(
              'عندك ياه ✅',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2E7D32),
              ),
            ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (!owned)
          FilledButton(
            key: const Key('shop_preview_buy'),
            style: FilledButton.styleFrom(
              backgroundColor: affordable
                  ? const Color(0xFF4CAF50)
                  : const Color(0xFF9E9E9E),
            ),
            onPressed: onBuy,
            child: Text(
              'اشتري · $price 🪙',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    );
  }
}

/// Box opening sequence, then the reward card. Used by the shop and by games
/// that drop a box (the prize must already be granted before calling this).
Future<void> showChestReveal(
  BuildContext context,
  ChestTier tier,
  ChestReward reward,
) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black87,
    builder: (context) => ChestOpenSequence(tier: tier, reward: reward),
  );
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => _ChestRewardDialog(tier: tier, reward: reward),
  );
}

/// Rarity chip on the reward card (common / rare / legendary).
class _RewardRarityChip extends StatelessWidget {
  const _RewardRarityChip({required this.rarity});
  final ItemRarity rarity;

  @override
  Widget build(BuildContext context) {
    final c = switch (rarity) {
      ItemRarity.common => const Color(0xFF78909C),
      ItemRarity.rare => const Color(0xFF1E88E5),
      ItemRarity.epic => const Color(0xFF8E44AD),
      ItemRarity.legendary => const Color(0xFFF59E0B),
    };
    return Container(
      key: Key('chest_reward_rarity_${rarity.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c, width: 1.5),
      ),
      child: Text(
        rarityLabelAr(rarity),
        style: TextStyle(color: c, fontSize: 14, fontWeight: FontWeight.w900),
      ),
    );
  }
}

/// Reward reveal after a chest opens.
class _ChestRewardDialog extends StatelessWidget {
  const _ChestRewardDialog({required this.tier, required this.reward});

  final ChestTier tier;
  final ChestReward reward;

  @override
  Widget build(BuildContext context) {
    final (_, text) = switch (reward.kind) {
      ChestRewardKind.outfit => (
        '',
        'طلعلك ${reward.item!.name}! لبسناه لفنك فوراً',
      ),
      ChestRewardKind.points => ('', 'رجعلك ${reward.points} عملة!'),
      ChestRewardKind.discount => (
        '',
        'ربحت خصم ${reward.discountPct}% على مشتريتك الجاية!',
      ),
    };
    final iconId = switch (reward.kind) {
      ChestRewardKind.outfit => reward.item!.id,
      ChestRewardKind.points => 'coins',
      ChestRewardKind.discount => 'discount',
    };
    return Dialog(
      key: const Key('chest_reward_dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 78),
            padding: const EdgeInsets.fromLTRB(20, 70, 20, 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF4FB3F6),
                  Color(0xFFBDE8FA),
                  Color(0xFFEAF8FF),
                ],
              ),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _ChestConfettiPainter()),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'مبروك!',
                        style: TextStyle(
                          color: Color(0xFF0D3B8E),
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(color: Colors.white, blurRadius: 6),
                            Shadow(color: Colors.white, blurRadius: 2),
                          ],
                        ),
                      ),
                      Text(
                        '${tier.emoji} ${tier.name}',
                        style: const TextStyle(
                          color: Color(0xFF1E5AA8),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.2, end: 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.elasticOut,
                        builder: (context, t, child) =>
                            Transform.scale(scale: t, child: child),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFFFFF3B0),
                                const Color(0xFFFFE082).withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                          child: ShopItemIcon(
                            key: const Key('chest_reward_icon'),
                            itemId: iconId,
                            size: 120,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _RewardRarityChip(rarity: rewardRarity(reward)),
                      const SizedBox(height: 6),
                      Text(
                        text,
                        key: const Key('chest_reward_text'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF123B6B),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(26),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF66BB6A), Color(0xFF2E7D32)],
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 6,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: TextButton(
                            key: const Key('chest_reward_ok'),
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text(
                              'يا سلام!',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Positioned(
            top: 0,
            child: FanakMascot(
              key: Key('chest_reward_fox'),
              mood: FanakMood.cheer,
              size: 130,
              useOutfit: false,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChestConfettiPainter extends CustomPainter {
  const _ChestConfettiPainter();

  static const _colors = [
    Color(0xFFFF5252),
    Color(0xFFFFC107),
    Color(0xFF42A5F5),
    Color(0xFF66BB6A),
    Color(0xFFAB47BC),
    Color(0xFFFF9800),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 34; i++) {
      final fx = ((i * 0.6180339) % 1.0);
      final fy = ((i * 0.3819660 + 0.13) % 1.0);
      final c = Offset(fx * size.width, fy * size.height * 0.8);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 0.9);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5, -2.5, 10, 5),
          const Radius.circular(1.5),
        ),
        Paint()..color = _colors[i % _colors.length].withValues(alpha: 0.85),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ChestConfettiPainter old) => false;
}

/// Small glossy circle with an emoji in it, Blitz-ball style.
class _GlossyDot extends StatelessWidget {
  const _GlossyDot({
    required this.color,
    required this.size,
    required this.child,
  });

  final Color color;
  final double size;
  final String child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.9,
          colors: [Colors.white.withValues(alpha: 0.85), color, color],
          stops: const [0.0, 0.45, 1.0],
        ),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Center(
        child: Text(child, style: TextStyle(fontSize: size * 0.45)),
      ),
    );
  }
}

class _Clouds extends StatelessWidget {
  const _Clouds();

  @override
  Widget build(BuildContext context) {
    Widget cloud(double top, double left, double w, double opacity) =>
        Positioned(
          top: top,
          left: left,
          child: Opacity(
            opacity: opacity,
            child: Container(
              width: w,
              height: w * 0.35,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(w * 0.2),
              ),
            ),
          ),
        );
    return Stack(
      children: [
        cloud(30, -40, 180, 0.7),
        cloud(90, 220, 220, 0.5),
        cloud(180, -60, 240, 0.4),
        cloud(300, 250, 170, 0.35),
      ],
    );
  }
}
