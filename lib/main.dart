import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/chat_page.dart';
import 'screens/habits_page.dart';
import 'screens/home_page.dart';
import 'screens/log_page.dart';
import 'screens/memory_page.dart';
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
  Map<String, dynamic> _data = {};
  bool _loading = true;
  Timer? _refreshTimer;

  static const _navKeys = [
    'home',
    'memory',
    'habits',
    'reminders',
    'settings',
  ];

  @override
  void initState() {
    super.initState();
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
    HapticFeedback.selectionClick();
    setState(() => _page = page);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final activeIndex = _navKeys.indexOf(_page);
    final selectedIndex = activeIndex < 0 ? 0 : activeIndex;

    final Widget page = switch (_page) {
      'chat' => ChatPage(
        onChanged: _refresh,
        onBack: () => _go('home'),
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

    return PopScope(
      canPop: _page == 'home',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page != 'home') _go('home');
      },
      child: Scaffold(
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: RelayMotion.fast,
            switchInCurve: RelayMotion.easeOut,
            switchOutCurve: RelayMotion.easeOut,
            transitionBuilder: (child, anim) =>
                FadeTransition(opacity: anim, child: child),
            child: KeyedSubtree(key: ValueKey(_page), child: page),
          ),
        ),
        bottomNavigationBar: _ModernBottomNav(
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
    (Icons.bookmark_border_rounded, Icons.bookmark_rounded, 'الذاكرة'),
    (Icons.check_rounded, Icons.check_circle_rounded, 'العادات'),
    (Icons.notifications_none_rounded, Icons.notifications_rounded, 'التذكيرات'),
    (Icons.settings_outlined, Icons.settings_rounded, 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: List.generate(_items.length, (i) {
                final item = _items[i];
                final active = i == selectedIndex;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: RelayMotion.fast,
                          curve: RelayMotion.easeOut,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? palette.mintSoft
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            active ? item.$2 : item.$1,
                            size: 21,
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
                            fontWeight: active
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: active ? palette.emerald : palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
