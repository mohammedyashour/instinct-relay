import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/box_sequence.dart';
import '../services/game_coins.dart';
import '../services/game_points.dart';
import '../services/shop.dart';
import '../services/shop_offers.dart';
import '../widgets/chest_open_sequence.dart';
import '../widgets/fanak_mascot.dart';
import '../widgets/shop_item_icon.dart';
import 'games/memory_page.dart';

/// Coins shop: spend coins from the ONE shared wallet (games + habits +
/// prayer) on mascot accessories, mystery chests and offers.
/// Three tabs: chests / outfits / offers. No real money, ever.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key, required this.points});

  final GamePoints points;

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  String _note = '';
  int _tab = 0; // 0 chests, 1 outfits, 2 offers

  static const _ink = Color(0xFF3A2A1E);
  static const _inkSoft = Color(0xFF5C6B7A);
  static const _green = Color(0xFF0E7C59);
  static const _greenDark = Color(0xFF0A5C43);
  static const _grey = Color(0xFF9E9E9E);
  static const _red = Color(0xFFE53935);

  static const _goldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFD54F), Color(0xFFFFB02E)],
  );

  /// Border / chip color per rarity tier.
  static Color rarityColor(ItemRarity r) => switch (r) {
    ItemRarity.common => const Color(0xFF78909C),
    ItemRarity.rare => const Color(0xFF1E88E5),
    ItemRarity.epic => const Color(0xFF8E44AD),
    ItemRarity.legendary => const Color(0xFFF59E0B),
  };

  @override
  void initState() {
    super.initState();
    ShopStore.instance.load();
    widget.points.load();
  }

  Future<bool> _buy(ShopItem item) async {
    final ok = await ShopStore.instance.buy(item, widget.points);
    if (!mounted) return ok;
    setState(() {
      _note = ok
          ? 'مبروك! اشتريت ${item.name}'
          : 'رصيدك ما بيكفي. العب واجمع عملات أكثر';
    });
    return ok;
  }

  Future<void> _buyOffer(ShopOffer offer) async {
    final ok = await ShopStore.instance.buyAtOffer(offer.item, offer.pct);
    if (!mounted) return;
    setState(() {
      _note = ok
          ? 'مبروك! اشتريت ${offer.item.name} بخصم'
          : 'رصيدك ما بيكفي. العب واجمع عملات أكثر';
    });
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

  Future<void> _previewChest(ChestTier tier) async {
    HapticFeedback.selectionClick();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          key: Key('shop_chest_preview_dialog_${tier.id}'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            tier.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final row in _oddsRows(tier))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${row.$2}% ${row.$1}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                _rangeLabel(tier),
                style: const TextStyle(fontSize: 12.5, color: _inkSoft),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final shop = ShopStore.instance;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: const IconThemeData(color: _greenDark),
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFBFE4F8), Color(0xFFDFF3FF), Color(0xFFF2FAFF)],
            ),
          ),
          child: SafeArea(
            child: AnimatedBuilder(
              animation: Listenable.merge([
                shop,
                widget.points,
                GameCoins.shared,
              ]),
              builder: (context, _) => ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
                children: [
                  _header(shop),
                  const SizedBox(height: 12),
                  _tabs(),
                  if (_note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        _note,
                        key: const Key('shop_note'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _greenDark,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (_tab == 0) ..._chestsTab(shop),
                  if (_tab == 1) ..._outfitsTab(shop),
                  if (_tab == 2) ..._offersTab(shop),
                  const SizedBox(height: 14),
                  const Text(
                    'كل المشتريات بعملات التطبيق فقط. لا يوجد شراء بمال حقيقي أبداً.',
                    key: Key('shop_no_money'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _inkSoft, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration _cardDeco({Color? border, double radius = 22}) => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(radius),
    border: border == null ? null : Border.all(color: border, width: 2),
    boxShadow: const [
      BoxShadow(color: Color(0x1A1E5AA8), blurRadius: 10, offset: Offset(0, 3)),
    ],
  );

  // --------------------------------------------------------------- header

  Widget _header(ShopStore shop) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(radius: 26),
      child: Row(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1B8F5A),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 6),
              ],
            ),
            child: ClipOval(
              child: FittedBox(
                fit: BoxFit.cover,
                child: FanakMascot(size: 64, animate: false),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'متجر العملات',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  'اجمع العملات واحصل على مكافآت رائعة',
                  style: TextStyle(color: _inkSoft, fontSize: 11.5),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text(
                      'رصيدك',
                      style: TextStyle(color: _inkSoft, fontSize: 12),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${GameCoins.shared.balance}',
                      key: const Key('shop_balance'),
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const _GlossyDot(
                      color: Color(0xFFFFC93C),
                      size: 30,
                      child: '🪙',
                    ),
                  ],
                ),
                if (shop.discountPct > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      key: const Key('shop_discount_banner'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_green, _greenDark],
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        '🎁 خصم ${shop.discountPct}% جاهز',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- tabs

  Widget _tabs() {
    const labels = ['الصناديق', 'الأزياء', 'العروض'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              key: Key('shop_tab_$i'),
              onTap: () => setState(() => _tab = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  gradient: _tab == i
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF14956B), _greenDark],
                        )
                      : null,
                  color: _tab == i ? null : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A1E5AA8),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _tab == i ? Colors.white : _greenDark,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // --------------------------------------------------------------- shared

  /// Item art: the delivered icon PNG, or the painter icon until it exists.
  Widget _itemArt(String id, double size) => SizedBox(
    width: size,
    height: size,
    child: Image.asset(
      'assets/images/shop/icon_$id.png',
      fit: BoxFit.contain,
      errorBuilder: (context, error, stack) => ShopItemIcon(itemId: id, size: size),
    ),
  );

  Widget _goldButton({
    Key? key,
    required String label,
    required VoidCallback onTap,
    bool enabled = true,
    double fontSize = 16,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: enabled ? _goldGradient : null,
        color: enabled ? null : const Color(0xFFD5D5D5),
        borderRadius: BorderRadius.circular(24),
        boxShadow: enabled
            ? const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 5,
                  offset: Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFF4A2D00),
                      fontSize: fontSize,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rarityPill(ItemRarity r, String id) {
    final c = rarityColor(r);
    return Container(
      key: Key('shop_rarity_$id'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.5)),
      ),
      child: Text(
        rarityLabelAr(r),
        style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w800),
      ),
    );
  }

  // --------------------------------------------------------- chests tab

  /// (label, percent, color) rows of a chest, computed from its weights.
  List<(String, int, Color)> _oddsRows(ChestTier t) {
    final total = t.outfitWeight + t.pointsWeight + t.discountWeight;
    int pct(int w) => (w * 100 / total).round();
    return [
      (
        t.preferExpensive ? 'زي عالي غالباً' : 'زي عشوائي',
        pct(t.outfitWeight),
        t.preferExpensive ? const Color(0xFF8E44AD) : const Color(0xFF2196F3),
      ),
      (
        'عملات ${t.pointsMin} إلى ${t.pointsMax}',
        pct(t.pointsWeight),
        const Color(0xFFFFB300),
      ),
      ('خصم ${t.discountPct}%', pct(t.discountWeight), const Color(0xFF1B9E5A)),
    ];
  }

  String _rangeLabel(ChestTier t) =>
      t.preferExpensive ? 'نادر إلى أسطوري' : 'شائع إلى نادر';

  List<Widget> _chestsTab(ShopStore shop) {
    final closet = [
      for (final i in kShopCatalog)
        if (i.kind == ShopKind.accessory && shop.isOwned(i.id)) i,
    ];
    return [
      for (final tier in kChestCatalog) ...[
        _chestCard(tier),
        const SizedBox(height: 12),
      ],
      const SizedBox(height: 4),
      Row(
        children: [
          const Text(
            'خزنتي',
            style: TextStyle(
              color: _greenDark,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 2, color: const Color(0x550E7C59))),
        ],
      ),
      const SizedBox(height: 8),
      if (closet.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Text(
            'خزنتك فاضية. افتح صندوق أو اشتري زي.',
            key: Key('shop_closet_empty'),
            style: TextStyle(color: _inkSoft, fontSize: 12.5),
          ),
        )
      else
        SizedBox(
          height: 124,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: closet.length,
            separatorBuilder: (context, index) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _closetCard(shop, closet[i]),
          ),
        ),
    ];
  }

  Widget _closetCard(ShopStore shop, ShopItem item) {
    final c = rarityColor(item.rarity);
    final wornOn = shop.worn.contains(item.id);
    return Container(
      key: Key('shop_closet_${item.id}'),
      width: 96,
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
      decoration: _cardDeco(border: c, radius: 18),
      child: Column(
        children: [
          Expanded(child: Center(child: _itemArt(item.id, 52))),
          Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 3),
            decoration: BoxDecoration(
              color: wornOn ? _green : c.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              wornOn ? '✓ مرتدى' : rarityLabelAr(item.rarity),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: wornOn ? Colors.white : c,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chestCard(ChestTier tier) {
    final affordable = GameCoins.shared.balance >= tier.price;
    final rows = _oddsRows(tier);
    final asset = tier.preferExpensive
        ? 'assets/images/shop/shop_box_treasure.png'
        : 'assets/images/shop/shop_box_surprise.png';
    final tint = tier.preferExpensive
        ? const [Color(0xFFB57CE8), Color(0xFF7B2FBF)]
        : const [Color(0xFFFFD27A), Color(0xFFE08A1E)];
    return Container(
      key: Key('shop_chest_${tier.id}'),
      padding: const EdgeInsets.all(12),
      decoration: _cardDeco(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tier.name,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                // 3-segment odds bar from the real weights.
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    children: [
                      for (var i = 0; i < rows.length; i++) ...[
                        if (i > 0) const SizedBox(width: 3),
                        Expanded(
                          flex: rows[i].$2 < 1 ? 1 : rows[i].$2,
                          child: Container(height: 9, color: rows[i].$3),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: r.$3,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${r.$2}% ${r.$1}',
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tier.preferExpensive
                        ? const Color(0xFFEBDDFB)
                        : const Color(0xFFDCEEFC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _rangeLabel(tier),
                    style: TextStyle(
                      color: tier.preferExpensive
                          ? const Color(0xFF7B2FBF)
                          : const Color(0xFF1E6FB8),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _goldButton(
                  key: Key('shop_chest_buy_${tier.id}'),
                  label: 'افتح ${tier.price} 🪙',
                  enabled: affordable,
                  onTap: () => _openChest(tier),
                  fontSize: 17,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 128,
            height: 160,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          tint[0].withValues(alpha: 0.55),
                          tint[1].withValues(alpha: 0.75),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 4,
                  right: 4,
                  top: 6,
                  bottom: 30,
                  child: Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stack) => Center(
                      child: Text(
                        tier.emoji,
                        style: const TextStyle(fontSize: 56),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 8,
                  child: Material(
                    color: Colors.white,
                    shape: StadiumBorder(
                      side: BorderSide(color: _green, width: 2),
                    ),
                    child: InkWell(
                      key: Key('shop_chest_preview_${tier.id}'),
                      customBorder: const StadiumBorder(),
                      onTap: () => _previewChest(tier),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'معاينة',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _greenDark,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------- outfits tab

  List<Widget> _outfitsTab(ShopStore shop) {
    final items = [
      for (final i in kShopCatalog)
        if (i.kind == ShopKind.accessory) i,
    ];
    return [
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.7,
        children: [for (final i in items) _outfitCard(shop, i)],
      ),
    ];
  }

  Widget _outfitCard(ShopStore shop, ShopItem item) {
    final owned = shop.isOwned(item.id);
    final wornOn = shop.worn.contains(item.id);
    final price = shop.priceFor(item);
    final discounted = !owned && shop.discountPct > 0;
    final affordable = GameCoins.shared.balance >= price;
    final c = rarityColor(item.rarity);
    return Container(
      decoration: _cardDeco(border: c.withValues(alpha: 0.7), radius: 20),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('shop_item_${item.id}'),
          borderRadius: BorderRadius.circular(20),
          onTap: () => _preview(shop, item),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
            child: Column(
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                _rarityPill(item.rarity, item.id),
                Expanded(
                  child: Center(
                    child: LayoutBuilder(
                      builder: (_, box) => _itemArt(
                        item.id,
                        (box.maxHeight < 84 ? box.maxHeight : 84).toDouble(),
                      ),
                    ),
                  ),
                ),
                if (owned) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F6EE),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF8FD3B0)),
                    ),
                    child: const Text(
                      '✓ مملوكة',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _green,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: Key('shop_wear_${item.id}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _green,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      onPressed: () => shop.toggleWorn(item.id),
                      child: Text(wornOn ? 'اخلعه' : 'البسه'),
                    ),
                  ),
                ] else ...[
                  if (discounted)
                    Text(
                      '${item.price}',
                      style: const TextStyle(
                        color: _red,
                        fontSize: 11.5,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: _goldButton(
                      key: Key('shop_buy_${item.id}'),
                      label: 'اشتري · $price 🪙',
                      enabled: affordable,
                      fontSize: 14,
                      onTap: () => _buy(item),
                    ),
                  ),
                  if (!affordable)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        'باقي ${price - GameCoins.shared.balance}',
                        style: const TextStyle(
                          color: _red,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------- offers tab

  String _countdown(DateTime end) {
    final d = end.difference(DateTime.now());
    if (d.isNegative) return 'انتهى العرض';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return 'ينتهي بعد $h س و$m د';
  }

  List<Widget> _offersTab(ShopStore shop) {
    final offers = offersFor(DateTime.now(), shop.owned);
    final games = [
      for (final i in kShopCatalog)
        if (i.kind == ShopKind.game) i,
    ];
    return [
      if (offers.isEmpty)
        Container(
          key: const Key('shop_offers_empty'),
          padding: const EdgeInsets.all(18),
          decoration: _cardDeco(),
          child: const Text(
            'ما في عروض اليوم. رجعت كل الأزياء عندك! 🎉',
            textAlign: TextAlign.center,
            style: TextStyle(color: _inkSoft, fontSize: 13.5),
          ),
        )
      else
        for (final o in offers) ...[
          _offerCard(shop, o),
          const SizedBox(height: 10),
        ],
      const SizedBox(height: 6),
      const Text(
        'ألعاب 🎮',
        style: TextStyle(
          color: _greenDark,
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 8),
      for (final g in games) _gameCard(shop, g),
    ];
  }

  Widget _offerCard(ShopStore shop, ShopOffer o) {
    final c = rarityColor(o.item.rarity);
    final affordable = GameCoins.shared.balance >= o.price;
    return Container(
      key: Key('shop_offer_${o.item.id}'),
      padding: const EdgeInsets.all(12),
      decoration: _cardDeco(border: c.withValues(alpha: 0.7), radius: 20),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _itemArt(o.item.id, 76),
              PositionedDirectional(
                top: -6,
                start: -6,
                child: Container(
                  key: Key('shop_offer_badge_${o.item.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '-${o.pct}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.kind == OfferKind.daily ? 'عرض اليوم' : 'عرض عشوائي',
                  style: TextStyle(
                    color: o.kind == OfferKind.daily ? _green : _inkSoft,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  o.item.name,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      '${o.item.price}',
                      style: const TextStyle(
                        color: _inkSoft,
                        fontSize: 13,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${o.price} 🪙',
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                Text(
                  _countdown(o.expiresAt),
                  key: Key('shop_offer_timer_${o.item.id}'),
                  style: const TextStyle(color: _inkSoft, fontSize: 11.5),
                ),
                const SizedBox(height: 6),
                _goldButton(
                  key: Key('shop_offer_buy_${o.item.id}'),
                  label: 'اشتري · ${o.price} 🪙',
                  enabled: affordable,
                  fontSize: 14,
                  onTap: () => _buyOffer(o),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gameCard(ShopStore shop, ShopItem item) {
    final owned = shop.isOwned(item.id);
    final price = shop.priceFor(item);
    final affordable = GameCoins.shared.balance >= price;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _cardDeco(
        border: rarityColor(item.rarity).withValues(alpha: 0.7),
        radius: 20,
      ),
      child: Row(
        children: [
          ShopItemIcon(itemId: item.id, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  key: Key('shop_item_${item.id}'),
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  owned ? 'عندك ياها' : '$price عملة',
                  style: const TextStyle(color: _inkSoft, fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (owned)
            FilledButton(
              key: Key('shop_play_${item.id}'),
              style: FilledButton.styleFrom(backgroundColor: _green),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MemoryPage(points: widget.points),
                ),
              ),
              child: const Text('العب'),
            )
          else
            SizedBox(
              width: 120,
              child: _goldButton(
                key: Key('shop_buy_${item.id}'),
                label: 'اشتري · $price 🪙',
                enabled: affordable,
                fontSize: 13.5,
                onTap: () => _buy(item),
              ),
            ),
        ],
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
