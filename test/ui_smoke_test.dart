import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/main.dart';
import 'package:instinct_relay/screens/notifications_page.dart';
import 'package:instinct_relay/screens/profile_setup_page.dart';
import 'package:instinct_relay/screens/settings_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:instinct_relay/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        CountryLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SafeArea(child: child)),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('settings hub shows six sections and appearance saves palette', (t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(SettingsPage(
      data: const {},
      onChanged: () {},
      themeMode: ThemeMode.system,
      onThemeChanged: (_) {},
      onOpen: (_) {},
    )));
    await t.pump(const Duration(milliseconds: 300));
    for (final s in ['الحساب', 'المظهر والثيمات', 'الإشعارات', 'الصلاة والأذان', 'الخصوصية', 'حول التطبيق']) {
      expect(find.text(s), findsOneWidget);
    }
    await t.tap(find.text('المظهر والثيمات'));
    await t.pumpAndSettle();
    await t.tap(find.text('أزرق المحيط'));
    await t.pumpAndSettle();
    expect(ThemeController.instance.paletteId, 'ocean');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ui_palette'), 'ocean');
  });

  testWidgets('country picker shows Arabic names + city sheet works', (t) async {
    await t.pumpWidget(host(const ProfileSetupPage(
      onDone: _noop,
    )));
    await t.pumpAndSettle();
    await t.tap(find.text('اختر دولتك'));
    await t.pumpAndSettle();
    expect(find.text('فلسطين'), findsWidgets);
    await t.tap(find.text('فلسطين').first);
    await t.pumpAndSettle();
    expect(find.text('اختر مدينتك'), findsOneWidget);
    await t.tap(find.text('اختر مدينتك'));
    await t.pumpAndSettle();
    expect(find.text('نابلس'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'نابل');
    await t.pumpAndSettle();
    expect(find.text('نابلس'), findsOneWidget);
    expect(find.text('الخليل'), findsNothing);
    await t.tap(find.text('نابلس'));
    await t.pumpAndSettle();
    expect(find.text('نابلس'), findsOneWidget);
  });

  testWidgets('notifications page renders empty state without native layer', (t) async {
    await t.pumpWidget(host(NotificationsPage(onBack: () {})));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('الإشعارات'), findsOneWidget);
  });

  testWidgets('every settings section opens without errors', (t) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(SettingsPage(
      data: const {},
      onChanged: () {},
      themeMode: ThemeMode.system,
      onThemeChanged: (_) {},
      onOpen: (_) {},
    )));
    await t.pump(const Duration(milliseconds: 300));
    for (final title in ['الحساب', 'المظهر والثيمات', 'الإشعارات', 'الصلاة والأذان', 'الخصوصية', 'حول التطبيق']) {
      await t.tap(find.text(title));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull, reason: title);
      await t.tap(find.byIcon(Icons.arrow_forward_rounded));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
    }
  });

  testWidgets('top bar: hamburger on the left, notifications on the right', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async => switch (call.method) {
        'authState' => {'signedIn': true, 'profileDone': true},
        'askNotifications' => {'showBatteryHint': false},
        _ => <String, Object?>{},
      },
    );
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.instinct.relay/app'), null));
    await t.pumpWidget(const InstinctRelayApp());
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 400));
    }
    final menu = t.getCenter(find.byIcon(Icons.menu_rounded));
    final bell = t.getCenter(find.byIcon(Icons.notifications_none_rounded).first);
    expect(menu.dx < bell.dx, isTrue);
    await t.tap(find.byIcon(Icons.menu_rounded));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('سجل الأوامر'), findsWidgets);
  });
}

void _noop() {}
