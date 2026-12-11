import 'dart:async';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'widgets/app_poller.dart';
import 'widgets/fanak_mascot.dart';
import 'services/fanak_wardrobe.dart';
import 'services/game_coins.dart';
import 'services/shop.dart';
import 'services/wallet_sync.dart';
import 'screens/account_page.dart';
import 'screens/auth_page.dart';
import 'screens/chat_page.dart';
import 'screens/habits_page.dart';
import 'screens/home_page.dart';
import 'screens/quran_page.dart';
import 'screens/tasbih_page.dart';
import 'screens/adhkar_page.dart';
import 'screens/worship_page.dart';
import 'screens/log_page.dart';
import 'screens/memory_page.dart';
import 'screens/notifications_page.dart';
import 'screens/models_page.dart';
import 'screens/pair_instinct_page.dart';
import 'screens/levels_page.dart';
import 'screens/pet_page.dart';
import 'screens/phoenix_siri_page.dart';
import 'screens/profile_setup_page.dart';
import 'screens/reminders_page.dart';
import 'screens/settings_page.dart';
import 'screens/steps_page.dart';
import 'screens/image_gen_page.dart';
import 'screens/image_studio_page.dart';
import 'screens/interests_page.dart';
import 'services/agent_model_pick.dart';
import 'services/interests.dart';
import 'services/steps_goal.dart';

import 'dart:io' show Directory;

import 'services/relay_api.dart';
import 'screens/mobile_code_page.dart';
import 'screens/mobile_code_ai_page.dart';
import 'services/code_ai.dart';
import 'services/native_code_chat.dart';
import 'screens/mobile_code_agent_page.dart';
import 'services/code_projects_io.dart';
import 'screens/xiaomi_setup_page.dart';
import 'screens/self_test_page.dart';
import 'screens/receipt_view_page.dart';
import 'services/code_workspace.dart';
import 'screens/games/games_page.dart';
import 'services/game_points.dart';
import 'services/games/game_brain.dart';
import 'theme/relay_scale.dart';
import 'theme/app_style.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'widgets/ui_kit.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FanakOutfit.instance.load();
  FanakGrowth.instance.load();
  FanakWardrobe.instance.load();
  GameCoins.shared.load();
  GamePoints.shared.load().then((_) {
    // Points wallet sync (account required; offline or signed-out just keeps the local wallet).
    WalletSyncBridge.instance.configure(
      push: (snap) async {
        final r = await RelayApi.pointsWalletSync(
          snap['total'] ?? 0,
          snap['lifetime'] ?? 0,
          DateTime.now().millisecondsSinceEpoch,
          coinsEarned: snap['coinsEarned'],
          coinsSpent: snap['coinsSpent'],
          wardrobe: ShopStore.instance.toSyncJson(),
        );
        if (r['ok'] != true) return null;
        final w = r['wardrobe'];
        if (w is String) await ShopStore.instance.adoptSyncJson(w);
        final t = r['total'], l = r['lifetime'];
        if (t is! num || l is! num) return null;
        final c = r['coins'];
        return <String, int>{
          'total': t.toInt(),
          'lifetime': l.toInt(),
          if (c is Map && c['earned'] is num && c['spent'] is num) ...{
            'coinsEarned': (c['earned'] as num).toInt(),
            'coinsSpent': (c['spent'] as num).toInt(),
          },
        };
      },
    );
    ShopStore.instance.load().then((_) {
      WalletSyncBridge.instance.syncNow();
      ShopStore.instance.addListener(() => WalletSyncBridge.instance.syncNow());
    });
    Timer.periodic(
      const Duration(seconds: 60),
      (_) => WalletSyncBridge.instance.syncNow(),
    );
  });
  Interests.load();
  runApp(const InstinctRelayApp());
}

class InstinctRelayApp extends StatefulWidget {
  const InstinctRelayApp({super.key});

  @override
  State<InstinctRelayApp> createState() => _InstinctRelayAppState();
}

class _InstinctRelayAppState extends State<InstinctRelayApp> {
  final _theme = ThemeController.instance;

  @override
  void initState() {
    super.initState();
    _theme.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _theme,
      builder: (context, _) => MaterialApp(
        title: 'Instinct Relay',
        debugShowCheckedModeBanner: false,
        themeMode: _theme.mode,
        theme: buildRelayTheme(Brightness.light, paletteId: _theme.paletteId),
        darkTheme: buildRelayTheme(
          Brightness.dark,
          paletteId: _theme.paletteId,
        ),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          CountryLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Builder(
          builder: (ctx) => AppStyleScope(
            styleId: _theme.styleId,
            child: RelayShell(
              themeMode: _theme.mode,
              onThemeChanged: _theme.setMode,
              onToggleTheme: () =>
                  _theme.toggleLightDark(Theme.of(ctx).brightness),
              onDashboardLoaded: (d) =>
                  _theme.applyRemoteMode(d['uiTheme']?.toString()),
            ),
          ),
        ),
      ),
    );
  }
}

class RelayShell extends StatefulWidget {
  const RelayShell({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
    required this.onToggleTheme,
    this.onDashboardLoaded,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final VoidCallback onToggleTheme;
  final ValueChanged<Map<String, dynamic>>? onDashboardLoaded;

  @override
  State<RelayShell> createState() => _RelayShellState();
}

class _RelayShellState extends State<RelayShell> with WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _page = 'home';
  // First-run gate: loading -> auth -> profile -> pair (optional) -> app
  String _gate = 'loading';
  bool _prompted = false;
  Map<String, dynamic> _data = {};
  bool _loading = true;
  AppPoller? _poller;

  /// Bottom bar slots, first = right-most in RTL. The middle slot is the raised chat button.
  static const _navKeys = ['home', 'reminders', 'chat', 'habits', 'settings'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkGate();
    StepsGoal.load();
    GamePoints.shared.load();
    _refresh();
    _poller = AppPoller(const Duration(seconds: 20), _refresh);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poller?.dispose();
    super.dispose();
  }

  /// Screen requested by a tapped notification, kept until the first-run gate is done.
  String? _queuedRoute;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _openNotificationRoute();
  }

  /// A notification tap opens the app on its own screen (route set by the native side).
  Future<void> _openNotificationRoute() async {
    try {
      final r = await RelayApi.takeRoute();
      if (r != null && r.isNotEmpty) _queuedRoute = r;
    } catch (_) {
      return; // no native side (tests, desktop preview)
    }
    _applyQueuedRoute();
  }

  void _applyQueuedRoute() {
    final r = _queuedRoute;
    if (r == null || !mounted || _gate != 'app') return;
    _queuedRoute = null;
    if (r == 'home') {
      setState(() => _page = 'home');
    } else {
      _go(r);
    }
  }

  /// Decides which first-run screen to show. Login is mandatory; the profile
  /// page follows when it is not done yet; pairing is offered only right after
  /// the profile and can be skipped.
  Future<void> _checkGate() async {
    try {
      final state = await RelayApi.authState();
      if (!mounted) return;
      final signedIn = state['signedIn'] == true;
      final profileDone = state['profileDone'] == true;
      setState(() {
        if (!signedIn) {
          _gate = 'auth';
          _page = 'home';
        } else if (!profileDone) {
          _gate = 'profile';
        } else if (_gate == 'loading' || _gate == 'auth') {
          _gate = 'app';
        }
      });
      _openNotificationRoute();
    } on MissingPluginException {
      // No native side (tests, desktop preview): show the app.
      if (mounted) setState(() => _gate = 'app');
    } on PlatformException {
      // A real native failure must not skip login: offer a retry.
      if (mounted) setState(() => _gate = 'error');
    }
  }

  /// Once, right after login: ask for the notification permission, then explain battery/autostart for background commands.
  Future<void> _postLoginPrompts() async {
    try {
      final res = await RelayApi.askNotifications();
      if (!mounted || res['showBatteryHint'] != true) return;
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('كي تصلك أوامر إنستينكت بالخلفية'),
          content: const Text(
            'اجعل التطبيق "بدون قيود" في إعدادات البطارية وفعّل التشغيل التلقائي، '
            'وإلا قد تتأخر الأوامر والتنبيهات عند إغلاق الشاشة.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لاحقاً'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('فتح الإعدادات'),
            ),
          ],
        ),
      );
      if (open == true) await RelayApi.openBatterySettings();
    } catch (_) {}
  }

  Future<void> _skipPair() async {
    if (mounted) setState(() => _gate = 'app');
  }

  Future<void> _refresh() async {
    try {
      final result = await RelayApi.dashboard();
      if (!mounted) return;
      // Fold habit/prayer points into the shared wallet (granted once each).
      GamePoints.shared.adoptRemotePoints(
        (result['points'] as num?)?.toInt() ?? 0,
      );
      setState(() {
        _data = result;
        Interests.adoptRemote(result['interests']);
        _loading = false;
      });
      widget.onDashboardLoaded?.call(result);
    } on PlatformException {
      if (mounted) setState(() => _loading = false);
    } on MissingPluginException {
      if (mounted) setState(() => _loading = false);
    }
  }

  static const _worshipChildren = {'quran', 'tasbih', 'adhkar', 'habits'};
  bool _fromWorship = false;

  void _go(String page) {
    if (_page == page) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    setState(() {
      _fromWorship = _page == 'worship' && _worshipChildren.contains(page);
      _page = page;
    });
    _refresh();
  }

  static String _pageTitle(String page) => switch (page) {
    'home' => 'الرئيسية',
    'reminders' => 'التذكيرات',
    'habits' => 'العادات',
    'settings' => 'الإعدادات',
    'memory' => 'الذاكرة',
    'log' => 'سجل الأوامر',
    'models' => 'النماذج',
    'account' || 'auth' || 'auth_recover' || 'pair' => 'الحساب',
    'profile_edit' => 'البيانات الشخصية',
    'pet' => 'فنك',
    'steps' => 'الخطوات',
    'images' => 'إنشاء صور',
    'code' => 'كود الجوال',
    'codeai' => 'مساعد الكود',
    'xiaomi' => 'إعداد شاومي',
    'selftest' => 'فحص التطبيق',
    'receipts' => 'إيصالات الأوامر',
    'interests' => 'اهتماماتك',
    'levels' => 'المستويات',
    _ => 'Instinct Relay',
  };

  String _backTarget() {
    if (_fromWorship && _worshipChildren.contains(_page)) return 'worship';
    return switch (_page) {
      'models' || 'account' || 'profile_edit' => 'settings',
      'notifications' => 'home',
      'pet' || 'steps' || 'images' || 'code' => 'home',
      'codeai' => 'code',
      'xiaomi' || 'selftest' => 'settings',
      'receipts' => 'log',
      'interests' => 'home',
      'levels' => 'pet',
      'auth' || 'auth_recover' => 'settings',
      'pair' => 'account',
      _ => 'home',
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_gate != 'app') {
      return Scaffold(
        body: SafeArea(
          child: switch (_gate) {
            'auth' => AuthPage(
              // No onBack: login is the mandatory first screen.
              onChanged: () {},
              onAuthenticated: (_) => _checkGate(),
              initialMode: AuthViewMode.signIn,
            ),
            'profile' => ProfileSetupPage(
              onDone: () async {
                // Already linked (e.g. re-login): the QR pairing step never shows.
                var linked = false;
                try {
                  linked = await RelayApi.linkState() == 'linked';
                } catch (_) {}
                if (mounted) setState(() => _gate = linked ? 'app' : 'pair');
              },
            ),
            'pair' => PairInstinctPage(
              onDone: () {
                setState(() => _gate = 'app');
                _applyQueuedRoute();
              },
              onSkip: _skipPair,
            ),
            'error' => Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 44),
                    const SizedBox(height: 12),
                    const Text(
                      'تعذر التحقق من حسابك. حاول مرة ثانية.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () {
                        setState(() => _gate = 'loading');
                        _checkGate();
                      },
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      );
    }
    if (!_prompted) {
      _prompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _postLoginPrompts());
    }
    final activeIndex = _navKeys.indexOf(_page);
    final selectedIndex = switch (_page) {
      'models' ||
      'account' ||
      'auth' ||
      'auth_recover' ||
      'profile_edit' ||
      'pair' => 4,
      'memory' ||
      'log' ||
      'pet' ||
      'levels' ||
      'steps' ||
      'images' ||
      'interests' ||
      'games' ||
      'code' ||
      'codeai' ||
      'xiaomi' ||
      'selftest' ||
      'receipts' => 0,
      'phoenix' => 2,
      _ => activeIndex < 0 ? 0 : activeIndex,
    };

    final Widget page = switch (_page) {
      'chat' => ChatPage(
        onChanged: _refresh,
        onBack: () => _go('home'),
        onOpenPhoenix: () => _go('phoenix'),
        points: GamePoints.shared.lifetime,
        serviceEnabled: _data['serviceEnabled'] == true,
      ),
      'memory' => const MemoryPage(),
      'notifications' => NotificationsPage(onBack: () => _go('home')),
      'habits' => ListenableBuilder(
        listenable: GamePoints.shared,
        builder: (context, _) => HabitsPage(data: _data, onChanged: _refresh),
      ),
      'reminders' => RemindersPage(onChanged: _refresh),
      'worship' => WorshipPage(data: _data, onBack: () => _go('home'), onOpen: _go, onPrayerTimes: () async {
        try { await RelayApi.openPrayer(); } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر فتح مواقيت الصلاة'))); }
      }),
      'quran' || 'quran_wird' => QuranPage(
        openWird: _page == 'quran_wird',
        onBack: () => _go(_backTarget()),
      ),
      'tasbih' => TasbihPage(onBack: () => _go(_backTarget())),
      'adhkar' => AdhkarPage(onBack: () => _go(_backTarget())),
      'settings' => SettingsPage(
        data: _data,
        onChanged: _refresh,
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
        onOpen: _go,
      ),
      'models' => ModelsPage(onBack: () => _go('settings')),
      'phoenix' => PhoenixSiriPage(onBack: () => _go('home')),
      'images' => ImageStudioPage(onBack: () => _go('home')),
      'games' => _GamesHost(
        onBack: () => _go('home'),
        modelLabel:
            (_data['chosenLlmLabel'] ?? _data['chosenLlm'])?.toString() ?? '',
      ),
      'code' => _CodeAiHost(
        onBack: () => _go('home'),
        modelLabel:
            (_data['chosenLlmLabel'] ?? _data['chosenLlm'])?.toString() ?? '',
        modelKey: _data['chosenLlm']?.toString() ?? '',
        modelParamsB: (_data['chosenLlmParamsB'] as num?)?.toDouble(),
        onOpenModels: () => _go('models'),
      ),
      'codeai' => _CodeAiHost(
        onBack: () => _go('code'),
        modelLabel:
            (_data['chosenLlmLabel'] ?? _data['chosenLlm'])?.toString() ?? '',
        modelKey: _data['chosenLlm']?.toString() ?? '',
        modelParamsB: (_data['chosenLlmParamsB'] as num?)?.toDouble(),
        onOpenModels: () => _go('models'),
      ),
      'xiaomi' => XiaomiSetupPage(onBack: () => _go('settings')),
      'selftest' => SelfTestPage(onBack: () => _go('settings')),
      'receipts' => ReceiptViewPage(onBack: () => _go('log')),
      'interests' => InterestsPage(
        onBack: () => _go('home'),
        onDone: () => _go('home'),
      ),
      'steps' => StepsPage(
        data: _data,
        onBack: () => _go('home'),
        onChanged: _refresh,
      ),
      'pet' => PetPage(
        data: _data,
        onBack: () => _go('home'),
        onOpenLevels: () => _go('levels'),
      ),
      'levels' => ListenableBuilder(
        listenable: GamePoints.shared,
        builder: (context, _) => LevelsPage(
          points: GamePoints.shared.lifetime,
          onBack: () => _go('pet'),
        ),
      ),
      'auth' => AuthPage(
        onBack: () => _go('settings'),
        onChanged: _refresh,
        initialMode: AuthViewMode.signIn,
      ),
      'auth_recover' => AuthPage(
        onBack: () => _go('account'),
        onChanged: _refresh,
        initialMode: AuthViewMode.recover,
      ),
      'profile_edit' => ProfileSetupPage(
        isOnboarding: false,
        onBack: () => _go('settings'),
        onDone: () {
          _refresh();
          _go('settings');
        },
      ),
      'pair' => PairInstinctPage(
        isOnboarding: false,
        onBack: () => _go('account'),
        onDone: () => _go('account'),
      ),
      'account' => AccountPage(
        onBack: () => _go('settings'),
        onOpenAuth: (mode) => _go(mode == 'recover' ? 'auth_recover' : 'auth'),
        onOpenProfile: () => _go('profile_edit'),
        onOpenPair: () => _go('pair'),
        onOpenLog: () => _go('log'),
        onOpenBackup: () => _go('settings'),
        onOpenLevels: () => _go('levels'),
        fennecLevel: FanakProgression.levelOf(GamePoints.shared.lifetime),
        fennecPoints: GamePoints.shared.lifetime,
        onChanged: () {
          _refresh();
          _checkGate();
        },
      ),
      'log' => LogPage(onChanged: _refresh, onBack: () => _go('home')),
      _ => ListenableBuilder(
        listenable: GamePoints.shared,
        builder: (context, _) => HomePage(
          data: _data,
          loading: _loading,
          onOpen: _go,
          onChanged: _refresh,
          themeMode: widget.themeMode,
          onToggleTheme: widget.onToggleTheme,
        ),
      ),
    };

    final hideNavBar = _page == 'phoenix' || _page == 'tasbih' || _page == 'adhkar' || _page == 'worship';
    final showTopBar =
        _page != 'phoenix' &&
        _page != 'chat' &&
        _page != 'notifications' &&
        _page != 'quran' &&
        _page != 'quran_wird' &&
        _page != 'tasbih' &&
        _page != 'adhkar' &&
        _page != 'worship' &&
        _page != 'pet' &&
        _page != 'levels' &&
        _page != 'steps' &&
        _page != 'images' &&
        _page != 'code' &&
        _page != 'codeai' &&
        _page != 'xiaomi' &&
        _page != 'selftest' &&
        _page != 'receipts' &&
        _page != 'interests';

    return PopScope(
      canPop: _page == 'home',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page != 'home') _go(_backTarget());
      },
      child: Scaffold(
        key: _scaffoldKey,
        // In RTL the end drawer opens from the physical left, next to the hamburger.
        endDrawer: _RelayDrawer(
          current: _page,
          onSelect: (key) {
            Navigator.of(context).pop();
            _go(key);
          },
        ),
        body: RelayBackdrop(
          child: SafeArea(
            child: Column(
              children: [
                if (showTopBar)
                  _TopBar(
                    title: _pageTitle(_page),
                    onMenu: () => _scaffoldKey.currentState?.openEndDrawer(),
                    onNotifications: () => _go('notifications'),
                  ),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(_page),
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: RelayMotion.fast,
                    curve: RelayMotion.easeOut,
                    builder: (context, opacity, child) =>
                        Opacity(opacity: opacity, child: child),
                    child: page,
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: hideNavBar
            ? null
            : _ModernBottomNav(
                selectedIndex: selectedIndex,
                onSelect: (i) => _go(_navKeys[i]),
                palette: p,
              ),
      ),
    );
  }
}

/// Bottom bar from the final mockups: white rounded-top bar, five equal tabs
/// separated by thin dividers, colored icon art, active tab in bold green.
class _ModernBottomNav extends StatelessWidget {
  const _ModernBottomNav({
    required this.selectedIndex,
    required this.onSelect,
    required this.palette,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final RelayPalette palette;

  static const _items = [
    ('nav-home', 'الرئيسية'),
    ('nav-reminders', 'التذكيرات'),
    ('nav-chat', 'المحادثة'),
    ('nav-habits', 'العادات'),
    ('nav-settings', 'الإعدادات'),
  ];

  Widget _icon(BuildContext context, int i, bool active, Color fg) {
    const names = ['home', 'bell', 'chat', 'target', 'gear'];
    final styleId = context.appStyleId;
    final size = context.s(56);
    // The classic style ships the original flat SVG icons.
    if (!AppStyles.usesPngNavIcons(styleId)) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: SvgPicture.asset(
            'assets/svg/${_items[i].$1}.svg',
            width: size * 0.75,
            height: size * 0.75,
            colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
          ),
        ),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        AppStyles.navIcon(styleId, names[i], active),
        fit: BoxFit.contain,
        // Until the designer art ships, fall back to the flat SVG icon.
        errorBuilder: (context, error, stack) => SvgPicture.asset(
          'assets/svg/${_items[i].$1}.svg',
          width: size * 0.75,
          height: size * 0.75,
          colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i) {
    final item = _items[i];
    final active = i == selectedIndex;
    final fg = active ? RelayDesign.green : const Color(0xFF5B6E86);
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: item.$2,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(i),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _icon(context, i, active, fg),
                SizedBox(height: context.s(2)),
                Text(
                  item.$2,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.s(26),
                    height: 1.2,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dark = palette.isDark;
    final divider = dark ? palette.line : const Color(0xFFD9E4EE);
    final children = <Widget>[];
    for (var i = 0; i < _items.length; i++) {
      if (i > 0) {
        children.add(
          Container(width: 1, height: context.s(70), color: divider),
        );
      }
      children.add(_tab(context, i));
    }
    final styleId = context.appStyleId;
    final glass = styleId == 'glass';
    final snow = styleId == 'snow';
    return Container(
      height: context.s(112) + bottom,
      padding: EdgeInsets.fromLTRB(context.s(12), context.s(6), context.s(12), bottom),
      decoration: BoxDecoration(
        color: glass || snow
            ? palette.surface.withValues(
                alpha: AppStyles.surfaceOpacity(styleId, dark) * 0.9)
            : palette.surface,
        image: glass
            ? const DecorationImage(
                image: AssetImage(AppStyles.glassNavBar),
                fit: BoxFit.fill,
                opacity: 0.85,
              )
            : null,
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.s(52))),
        border: snow
            ? Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: dark ? 0.25 : 0.7),
                  width: 1.5,
                ),
              )
            : null,
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: RelayDesign.cardShadow,
                  blurRadius: 24,
                  offset: const Offset(0, -6),
                ),
              ],
      ),
      child: Row(children: children),
    );
  }
}

/// Top bar: hamburger on the physical left, notifications on the physical right.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.onMenu,
    required this.onNotifications,
  });

  final String title;
  final VoidCallback onMenu;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget btn(IconData icon, String label, VoidCallback onTap) => Semantics(
      button: true,
      label: label,
      child: IconButton(
        onPressed: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        tooltip: label,
        icon: Icon(icon, color: p.ink),
        style: IconButton.styleFrom(
          backgroundColor: p.surface,
          side: BorderSide(color: p.line),
          fixedSize: const Size(44, 44),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            btn(Icons.menu_rounded, 'القائمة', onMenu),
            Expanded(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                btn(
                  Icons.notifications_none_rounded,
                  'الإشعارات',
                  onNotifications,
                ),
                Positioned(
                  top: 6,
                  right: 7,
                  child: IgnorePointer(
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: p.danger,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.surface, width: 1.3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RelayDrawer extends StatelessWidget {
  const _RelayDrawer({required this.current, required this.onSelect});

  final String current;
  final ValueChanged<String> onSelect;

  static const _items = [
    ('home', Icons.home_rounded, 'الرئيسية'),
    ('chat', Icons.chat_bubble_rounded, 'المحادثة'),
    ('phoenix', Icons.graphic_eq_rounded, 'فينكس الصوتي'),
    ('reminders', Icons.alarm_rounded, 'التذكيرات'),
    ('habits', Icons.check_circle_rounded, 'العادات'),
    ('memory', Icons.psychology_alt_rounded, 'الذاكرة'),
    ('models', Icons.hub_rounded, 'النماذج المحلية'),
    ('log', Icons.history_rounded, 'سجل الأوامر'),
    ('notifications', Icons.notifications_rounded, 'الإشعارات'),
    ('account', Icons.person_rounded, 'الحساب والربط'),
    ('profile_edit', Icons.badge_outlined, 'البيانات الشخصية'),
    ('settings', Icons.settings_rounded, 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Drawer(
      backgroundColor: p.canvas,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
              child: Text(
                'Instinct Relay',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: p.emerald,
                ),
              ),
            ),
            for (final it in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  selected: it.$1 == current,
                  selectedTileColor: p.mintSoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Icon(
                    it.$2,
                    color: it.$1 == current ? p.emerald : p.muted,
                  ),
                  title: Text(
                    it.$3,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: it.$1 == current ? p.emerald : p.ink,
                    ),
                  ),
                  onTap: () => onSelect(it.$1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CodeHost extends StatefulWidget {
  const _CodeHost({required this.onBack, this.onOpenAi});
  final VoidCallback onBack;
  final VoidCallback? onOpenAi;
  @override
  State<_CodeHost> createState() => _CodeHostState();
}

class _CodeHostState extends State<_CodeHost> {
  late final Future<String> _root = RelayApi.filesDir().then((p) async {
    if (p.isNotEmpty)
      await Directory(p + '/code_projects/default').create(recursive: true);
    return p;
  });
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _root,
      builder: (ctx, snap) {
        if (snap.hasError ||
            (snap.connectionState == ConnectionState.done &&
                (snap.data ?? '').isEmpty)) {
          return const Center(child: Text('تعذّر فتح مجلد المشاريع'));
        }
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        final dir = Directory('${snap.data}/code_projects/default');
        return MobileCodePage(
          store: DirCodeStore(dir),
          onBack: widget.onBack,
          onOpenAi: widget.onOpenAi,
        );
      },
    );
  }
}

/// Host for the Mobile Code AI assistant page (phase 2). Backend is the scripted Fake until the native streaming call lands; then it swaps to the offline model, no cloud.
class _CodeAiHost extends StatefulWidget {
  const _CodeAiHost({
    required this.onBack,
    this.modelLabel = '',
    this.modelKey = '',
    this.modelParamsB,
    this.onOpenModels,
  });
  final VoidCallback onBack;
  final String modelLabel;
  final String modelKey;
  final double? modelParamsB;
  final VoidCallback? onOpenModels;
  @override
  State<_CodeAiHost> createState() => _CodeAiHostState();
}

class _CodeAiHostState extends State<_CodeAiHost> {
  late final Future<String> _root = RelayApi.filesDir().then((p) async {
    if (p.isNotEmpty)
      await Directory(p + '/code_projects/default').create(recursive: true);
    return p;
  });
  final CodeSessionStore _sessions = CodeSessionStore();
  final CodeAgentPermissions _perms = CodeAgentPermissions();
  // Offline-only backend on the downloaded chat model; swaps to Fake only in tests. The Java half (codeAiStart/codeAiCancel/codeAiEvent) lands in v143.
  late CodeChatBackend _backend = NativeCodeChatBackend(
    label: widget.modelLabel.isEmpty ? 'الموديل المحلي' : widget.modelLabel,
  );
  List<InstalledLlm> _installed = const [];
  String? _currentKey;
  String? _userKey;
  @override
  void initState() {
    super.initState();
    RelayApi.modelsState()
        .then((st) {
          if (!mounted) return;
          final list = parseInstalledLlms(st);
          final pick = pickAgentModel(
            list,
            userKey: _userKey,
            chatKey: widget.modelKey.isEmpty ? null : widget.modelKey,
          );
          setState(() {
            _installed = list;
            if (pick != null) _useModel(pick);
          });
        })
        .catchError((_) {});
  }

  void _useModel(InstalledLlm m) {
    _currentKey = m.key;
    _backend = NativeCodeChatBackend(label: m.label, modelKey: m.key);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _root,
      builder: (ctx, snap) {
        if (snap.hasError ||
            (snap.connectionState == ConnectionState.done &&
                (snap.data ?? '').isEmpty)) {
          return const Center(child: Text('تعذّر فتح مجلد المشاريع'));
        }
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        return MobileCodeAgentPage(
          projects: DirCodeProjects(Directory('${snap.data}/code_projects')),
          backend: _backend,
          permissions: _perms,
          modelParamsB: widget.modelParamsB,
          installedModels: _installed,
          currentModelKey:
              _currentKey ?? (widget.modelKey.isEmpty ? null : widget.modelKey),
          onSwitchModel: (k) {
            for (final m in _installed) {
              if (m.key == k)
                setState(() {
                  _userKey = k;
                  _useModel(m);
                });
            }
          },
          onOpenModels: widget.onOpenModels,
          onBack: widget.onBack,
        );
      },
    );
  }
}

/// Games lobby host: owns the points store and builds offline game brains.
class _GamesHost extends StatefulWidget {
  const _GamesHost({required this.onBack, required this.modelLabel});
  final VoidCallback onBack;
  final String modelLabel;
  @override
  State<_GamesHost> createState() => _GamesHostState();
}

class _GamesHostState extends State<_GamesHost> {
  final GamePoints _points = GamePoints.shared;
  List<InstalledLlm> _installed = const [];

  @override
  void initState() {
    super.initState();
    _points.load();
    RelayApi.modelsState()
        .then((st) {
          if (!mounted) return;
          setState(() => _installed = parseInstalledLlms(st));
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return GamesPage(
      points: _points,
      makeBrain: ({String? modelKey, double? temp}) =>
          GameModelClient(modelKey: modelKey, temp: temp ?? 0.7),
      installed: _installed,
      modelLabel: widget.modelLabel.isEmpty ? null : widget.modelLabel,
    );
  }
}
