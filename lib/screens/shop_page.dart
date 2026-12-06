import 'package:flutter/material.dart';

import '../services/game_points.dart';
import '../services/shop.dart';
import '../widgets/fanak_mascot.dart';
import 'games/memory_page.dart';

/// Points shop: spend game points on mascot accessories, mystery chests and
/// game unlocks. Playful sky-and-clouds look like the games. No real money.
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
  static const _orange = Color(0xFFFF9F45);

  @override
  void initState() {
    super.initState();
    ShopStore.instance.load();
    widget.points.load();
  }

  Future<void> _buy(ShopItem item) async {
    final ok = await ShopStore.instance.buy(item, widget.points);
    setState(() {
      _note = ok
          ? 'مبروك! اشتريت ${item.name}'
          : 'رصيدك ما بيكفي. العب واجمع نقاط أكثر';
    });
  }

  Future<void> _openChest(ChestTier tier) async {
    final reward = await ShopStore.instance.buyChest(tier, widget.points);
    if (!mounted) return;
    if (reward == null) {
      setState(() {
        _note = 'رصيدك ما بيكفي للصندوق. العب واجمع نقاط أكثر';
      });
      return;
    }
    setState(() => _note = '');
    await showDialog<void>(
      context: context,
      builder: (context) => _ChestRewardDialog(tier: tier, reward: reward),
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
        title: const Text('متجر النقاط', style: TextStyle(color: Colors.white)),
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
                animation: Listenable.merge([shop, widget.points]),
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
                            shadows: [Shadow(color: Colors.black26, blurRadius: 2)],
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
                      'كل المشتريات بنقاط الألعاب فقط. لا يوجد شراء بمال حقيقي أبداً.',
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
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _GlossyDot(color: Color(0xFFFFC93C), size: 26, child: '⭐'),
              const SizedBox(width: 8),
              Text(
                'رصيدك: ${widget.points.total} نقطة',
                key: const Key('shop_balance'),
                style: const TextStyle(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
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
            style: const TextStyle(color: Color(0xFF6B6B6B), fontSize: 10.5, height: 1.35),
          ),
          const SizedBox(height: 8),
          _priceBall(tier.price),
          const SizedBox(height: 8),
          FilledButton(
            key: Key('shop_chest_buy_${tier.id}'),
            style: FilledButton.styleFrom(
              backgroundColor: _green,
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
      '$price نقطة',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12.5,
        fontWeight: FontWeight.w900,
        shadows: [Shadow(color: Colors.black26, blurRadius: 2)],
      ),
    ),
  );

  Widget _itemCard(ShopStore shop, ShopItem item) {
    final owned = shop.isOwned(item.id);
    final wornOn = shop.worn.contains(item.id);
    final discounted = !owned && shop.discountPct > 0;
    final price = shop.priceFor(item);
    return Container(
      key: Key('shop_item_${item.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          _GlossyDot(
            color: item.kind == ShopKind.accessory
                ? const Color(0xFF66BB6A)
                : const Color(0xFFAB47BC),
            size: 40,
            child: item.kind == ShopKind.accessory ? '🧢' : '🎮',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (owned)
                  const Text(
                    'عندك ياه',
                    style: TextStyle(color: Color(0xFF6B6B6B), fontSize: 12),
                  )
                else if (discounted)
                  Text(
                    '${item.price} ← $price نقطة بخصمك!',
                    style: const TextStyle(
                      color: Color(0xFFE53935),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else
                  Text(
                    '$price نقطة',
                    style: const TextStyle(color: Color(0xFF6B6B6B), fontSize: 12),
                  ),
              ],
            ),
          ),
          if (!owned)
            FilledButton(
              key: Key('shop_buy_${item.id}'),
              style: FilledButton.styleFrom(backgroundColor: _green),
              onPressed: () => _buy(item),
              child: const Text('اشتري'),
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
    final (emoji, text) = switch (reward.kind) {
      ChestRewardKind.outfit => (
        '🎉',
        'طلعلك ${reward.item!.name}! لبسناه لفنك فوراً',
      ),
      ChestRewardKind.points => ('🪙', 'رجعلك ${reward.points} نقطة!'),
      ChestRewardKind.discount => (
        '🏷️',
        'ربحت خصم ${reward.discountPct}% على مشتريتك الجاية!',
      ),
    };
    return AlertDialog(
      key: const Key('chest_reward_dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        '${tier.emoji} ${tier.name}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 44)),
          const SizedBox(height: 8),
          Text(
            text,
            key: const Key('chest_reward_text'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14.5),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          key: const Key('chest_reward_ok'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF4CAF50),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('يا سلام!'),
        ),
      ],
    );
  }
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
