import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/account_page.dart';
import 'screens/auth_page.dart';
import 'screens/chat_page.dart';
import 'screens/habits_page.dart';
import 'screens/home_page.dart';
import 'screens/log_page.dart';
import 'screens/memory_page.dart';
import 'screens/models_page.dart';
import 'screens/pair_instinct_page.dart';
import 'screens/phoenix_siri_page.dart';
import 'screens/pet_page.dart';
import 'screens/profile_setup_page.dart';
import 'screens/reminders_page.dart';
import 'screens/settings_page.dart';
import 'services/relay_api.dart';
import 'theme/app_theme.dart';

void main() => runApp(const InstinctRelayApp());

class InstinctRelayApp extends StatefulWidget {
  const InstinctRelayApp({super.key});

  @override
  State<InstinctRelayApp> createState() => _InstinctRelayAppState();
}

class _InstinctRelayAppState extends State<InstinctRelayApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    RelayApi.preference('ui_theme', raw).catchError((_) => false);
  }

  void _toggleLightDark(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  void _syncThemeFromDashboard(Map<String, dynamic> data) {
    final saved = data['uiTheme']?.toString();
    final target = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => null,
    };
    if (target != null && target != _themeMode) {
      setState(() => _themeMode = target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Instinct Relay',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: buildRelayTheme(Brightness.light),
      darkTheme: buildRelayTheme(Brightness.dark),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: Builder(
        builder: (ctx) => RelayShell(
          themeMode: _themeMode,
          onThemeChanged: _setThemeMode,
          onToggleTheme: () => _toggleLightDark(ctx),
          onDashboardLoaded: _syncThemeFromDashboard,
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

class _RelayShellState extends State<RelayShell> {
  String _page = 'home';
  // First-run gate: loading -> auth -> profile -> pair (optional) -> app
  String _gate = 'loading';
  bool _prompted = false;
  Map<String, dynamic> _data = {};
  bool _loading = true;
  Timer? _refreshTimer;

  /// Bottom bar slots, first = right-most in RTL. The middle slot is the raised chat button.
  static const _navKeys = ['home', 'reminders', 'chat', 'habits', 'settings'];

  @override
  void initState() {
    super.initState();
    _checkGate();
    _refresh();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _refresh(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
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
    } on PlatformException {
      if (mounted) setState(() => _gate = 'app');
    } on MissingPluginException {
      if (mounted) setState(() => _gate = 'app');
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
    await RelayApi.preference('pair_skipped', true).catchError((_) => false);
    if (mounted) setState(() => _gate = 'app');
  }

  Future<void> _refresh() async {
    try {
      final result = await RelayApi.dashboard();
      if (!mounted) return;
      setState(() {
        _data = result;
        _loading = false;
      });
      widget.onDashboardLoaded?.call(result);
    } on PlatformException {
      if (mounted) setState(() => _loading = false);
    } on MissingPluginException {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _go(String page) {
    if (_page == page) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    setState(() => _page = page);
    _refresh();
  }

  String _backTarget() {
    return switch (_page) {
      'models' || 'account' || 'profile_edit' => 'settings',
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
              onDone: () => setState(() => _gate = 'pair'),
            ),
            'pair' => PairInstinctPage(
              onDone: () => setState(() => _gate = 'app'),
              onSkip: _skipPair,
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
      'models' || 'account' || 'auth' || 'auth_recover' || 'profile_edit' || 'pair' => 4,
      'memory' || 'log' => 0,
      'phoenix' => 2,
      'pet' => 0,
      _ => activeIndex < 0 ? 0 : activeIndex,
    };

    final Widget page = switch (_page) {
      'chat' => ChatPage(
        onChanged: _refresh,
        onBack: () => _go('home'),
        onOpenPhoenix: () => _go('phoenix'),
        points: (_data['points'] as num?)?.toInt() ?? 0,
        serviceEnabled: _data['serviceEnabled'] == true,
      ),
      'memory' => const MemoryPage(),
      'habits' => HabitsPage(data: _data, onChanged: _refresh),
      'reminders' => RemindersPage(onChanged: _refresh),
      'settings' => SettingsPage(
        data: _data,
        onChanged: _refresh,
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
        onOpen: _go,
      ),
      'models' => ModelsPage(onBack: () => _go('settings')),
      'phoenix' => PhoenixSiriPage(onBack: () => _go('home')),
      'pet' => PetPage(
        points: (_data['points'] as num?)?.toInt() ?? 0,
        onBack: () => _go('home'),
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
        onOpenAuth: (mode) =>
            _go(mode == 'recover' ? 'auth_recover' : 'auth'),
        onOpenProfile: () => _go('profile_edit'),
        onOpenPair: () => _go('pair'),
        onChanged: () {
          _refresh();
          _checkGate();
        },
      ),
      'log' => LogPage(onChanged: _refresh, onBack: () => _go('home')),
      _ => HomePage(
        data: _data,
        loading: _loading,
        onOpen: _go,
        onChanged: _refresh,
        themeMode: widget.themeMode,
        onToggleTheme: widget.onToggleTheme,
      ),
    };

    final hideNavBar = _page == 'phoenix';

    return PopScope(
      canPop: _page == 'home',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page != 'home') _go(_backTarget());
      },
      child: Scaffold(
        body: SafeArea(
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
    (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
    (Icons.notifications_none_rounded, Icons.notifications_rounded, 'التذكيرات'),
    (Icons.chat_bubble_rounded, Icons.chat_bubble_rounded, 'المحادثة'), // center, raised
    (Icons.check_rounded, Icons.check_circle_rounded, 'العادات'),
    (Icons.settings_outlined, Icons.settings_rounded, 'الإعدادات'),
  ];

  Widget _tab(int i) {
    final item = _items[i];
    final active = i == selectedIndex;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: item.$3,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: RelayMotion.fast,
                curve: RelayMotion.easeOut,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: active ? palette.mintSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  active ? item.$2 : item.$1,
                  size: 22,
                  color: active ? palette.emerald : palette.muted,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.$3,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? palette.emerald : palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Label slot under the raised button (the button itself is drawn above the bar so it stays tappable).
  Widget _centerLabel() {
    final active = selectedIndex == 2;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(2),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              'المحادثة',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? palette.emerald : palette.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _centerButton() {
    return Semantics(
      button: true,
      selected: selectedIndex == 2,
      label: 'المحادثة',
      child: GestureDetector(
        onTap: () => onSelect(2),
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [palette.emerald, palette.emeraldDeep],
            ),
            border: Border.all(color: palette.surface, width: 4),
            boxShadow: [
              BoxShadow(
                color: palette.emerald.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 26),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: 68 + 24 + bottom,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 68 + bottom,
            child: Container(
              padding: EdgeInsets.fromLTRB(6, 6, 6, 6 + bottom),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(top: BorderSide(color: palette.line)),
              ),
              child: Row(
                children: [_tab(0), _tab(1), _centerLabel(), _tab(3), _tab(4)],
              ),
            ),
          ),
          Positioned(top: 0, child: _centerButton()),
        ],
      ),
    );
  }
}
