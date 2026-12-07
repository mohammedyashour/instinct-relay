import 'package:flutter/material.dart';

import '../../services/agent_model_pick.dart';
import '../../services/game_coins.dart';
import '../../services/game_points.dart';
import '../../services/games/game_brain.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';
import 'bingo_page.dart';
import 'chess_page.dart';
import '../shop_page.dart';
import '../../services/shop.dart';
import 'dama_page.dart';
import 'memory_page.dart';
import 'hangman_page.dart';
import 'riddles_page.dart';
import 'rps_page.dart';
import 'trivia_page.dart';
import 'twenty_q_page.dart';
import 'word_chain_page.dart';
import 'penalty_page.dart';
import 'naval_page.dart';
import 'treasure_page.dart';
import 'xo_nearby_page.dart';
import 'xo_page.dart';
import '../sound_check_page.dart';
import '../spike3d_page.dart';
import 'runner/runner_page.dart';

/// The games lobby: play against the installed on-device models, offline.
class GamesPage extends StatelessWidget {
  const GamesPage({
    super.key,
    required this.points,
    required this.makeBrain,
    this.installed = const [],
    this.modelLabel,
  });

  final GamePoints points;
  final GameBrain Function({String? modelKey, double temp}) makeBrain;
  final List<InstalledLlm> installed;

  /// Name of the installed model shown as the XO opponent.
  final String? modelLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        GestureDetector(
          key: const Key('games_header_hidden'),
          behavior: HitTestBehavior.opaque,
          onLongPress: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const Spike3dPage())),
          child: PageHeader(
            title: 'الألعاب',
            subtitle: 'العب ضد موديلات جهازك · أوفلاين بالكامل',
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 14),
            trailing: SurfaceCard(
              key: const Key('games_points'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: EdgeInsets.zero,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.stars_rounded, color: p.amber, size: 18),
                  const SizedBox(width: 6),
                  ListenableBuilder(
                    listenable: GameCoins.shared,
                    builder: (_, _) => Text(
                      '${GameCoins.shared.balance}',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SurfaceCard(
          key: const Key('games_penalty'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PenaltyPage(points: points),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.sports_soccer_rounded, color: p.emerald, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ضربات الجزاء',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '5 ركلات ضد فنك · 3 مستويات · الفوز حتى 50 عملة',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        SurfaceCard(
          key: const Key('games_treasure'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const TreasurePage()),
          ),
          child: Row(
            children: [
              Icon(Icons.diamond_rounded, color: p.emerald, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'جزيرة الكنز',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '3 حفرات كل يوم · عملات وجواهر وصندوق كنز',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        SurfaceCard(
          key: const Key('games_naval'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => NavalPage(points: points)),
          ),
          child: Row(
            children: [
              Icon(Icons.sailing_rounded, color: p.emerald, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'معركة السفن',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'مبارزة ضد القرصان · الرياح والصخور والمدافع',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        SurfaceCard(
          key: const Key('games_xo'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => XoPage(points: points)),
          ),
          child: Row(
            children: [
              Icon(Icons.grid_3x3_rounded, color: p.emerald, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'إكس أو',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '3 مستويات · الفوز حتى 50 عملة',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        SurfaceCard(
          key: const Key('games_xo_nearby'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => XoNearbyPage(points: points),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.bluetooth_rounded, color: p.indigo, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'إكس أو مع صديق',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'بلوتوث · جهازين قريبين · بدون إنترنت',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        SurfaceCard(
          key: const Key('games_bingo'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => BingoPage(points: points)),
          ),
          child: Row(
            children: [
              Icon(Icons.grid_on_rounded, color: p.indigo, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'بينغو',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'فينكس ينادي وأنت تشطب · ستايل Bingo Blitz',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        SurfaceCard(
          key: const Key('games_char_viewer'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const Spike3dPage())),
          child: Row(
            children: [
              Icon(Icons.threed_rotation_rounded, color: p.indigo, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'عارض الشخصية 3D',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'دوّر فينكس وجرّب القبعة والنظارة والشال',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        SurfaceCard(
          key: const Key('games_sound_check'),
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SoundCheckPage()),
          ),
          child: Row(
            children: [
              Icon(Icons.volume_up_rounded, color: p.indigo, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'فحص الأصوات',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'جرّب كل صوت: رقصات، ألعاب، ومسار المنبّه',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_hangman'),
          icon: Icons.abc_rounded,
          color: p.emerald,
          title: 'خمّن الكلمة',
          subtitle: 'الموديل يختار كلمة وأنت تخمّن',
          child: HangmanPage(points: points, makeBrain: makeBrain),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_trivia'),
          icon: Icons.quiz_rounded,
          color: p.amber,
          title: 'أسئلة ثقافية',
          subtitle: '5 أسئلة · كل صح +5 عملات',
          child: TriviaPage(points: points, makeBrain: makeBrain),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_riddles'),
          icon: Icons.psychology_alt_rounded,
          color: p.indigo,
          title: 'ألغاز',
          subtitle: 'الموديل يلغّز وأنت تحل',
          child: RiddlesPage(points: points, makeBrain: makeBrain),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_chain'),
          icon: Icons.link_rounded,
          color: p.emerald,
          title: 'آخر حرف',
          subtitle: 'سلسلة كلمات عربية مع الموديل',
          child: WordChainPage(points: points, makeBrain: makeBrain),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_twentyq'),
          icon: Icons.help_center_rounded,
          color: p.amber,
          title: '٢٠ سؤالاً',
          subtitle: 'الموديل يخمّن ما تفكّر فيه',
          child: TwentyQPage(points: points, makeBrain: makeBrain),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_runner'),
          icon: Icons.directions_run_rounded,
          color: p.indigo,
          title: 'جري فينكس 3D',
          subtitle: '٣ مسارات · اقفز وانزلق واجمع العملات',
          child: const RunnerPage(),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_rps'),
          icon: Icons.back_hand_rounded,
          color: p.indigo,
          title: 'حجرة ورقة مقص',
          subtitle: 'أفضل من 3 · خفيفة وسريعة',
          child: RpsPage(points: points, makeBrain: makeBrain),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_chess'),
          icon: Icons.castle_rounded,
          color: p.indigo,
          title: 'شطرنج',
          subtitle: 'قواعد كاملة · محرّك محلي بدون موديل',
          child: ChessPage(points: points),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_dama'),
          icon: Icons.grid_on_rounded,
          color: p.emerald,
          title: 'ضاما',
          subtitle: 'قواعد كاملة · محرّك محلي بدون موديل',
          child: DamaPage(points: points),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_memory'),
          icon: Icons.extension_rounded,
          color: p.amber,
          title: 'لعبة الذاكرة',
          subtitle: ShopStore.instance.isOwned('game_memory')
              ? 'طابق الأزواج · الفوز 20 عملة'
              : 'مقفلة · تُفتح من المتجر بـ 1500 عملة',
          child: ShopStore.instance.isOwned('game_memory')
              ? MemoryPage(points: points)
              : ShopPage(points: points),
        ),
        _gameTile(
          context,
          p,
          key: const Key('games_shop'),
          icon: Icons.storefront_rounded,
          color: p.emerald,
          title: 'متجر العملات',
          subtitle: 'بدّل عملاتك بأزياء لفنك وألعاب جديدة',
          child: ShopPage(points: points),
        ),
        const SizedBox(height: 6),
        Text(
          'العملات تنحفظ على جهازك فقط. كل لعبة تشتغل أوفلاين بدون إنترنت.',
          key: const Key('games_privacy'),
          textAlign: TextAlign.center,
          style: TextStyle(color: p.muted, fontSize: 11.5),
        ),
      ],
    );
  }
}

Widget _gameTile(
  BuildContext context,
  RelayPalette p, {
  required Key key,
  required IconData icon,
  required Color color,
  required String title,
  required String subtitle,
  required Widget child,
}) {
  return SurfaceCard(
    key: key,
    margin: const EdgeInsets.only(bottom: 10),
    onTap: () =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => child)),
    child: Row(
      children: [
        Icon(icon, color: color, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(subtitle, style: TextStyle(color: p.muted, fontSize: 12)),
            ],
          ),
        ),
        Icon(Icons.chevron_left_rounded, color: p.muted),
      ],
    ),
  );
}
