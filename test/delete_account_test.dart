import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/delete_account_page.dart';
import 'package:instinct_relay/theme/app_theme.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildRelayTheme(Brightness.light),
      locale: const Locale('ar'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map<String, dynamic>? deleteResult;
  Map<String, dynamic>? reauthInfo;
  final deleteArgs = <Map?>[];
  final reauthCalls = <Map?>[];

  setUp(() {
    deleteResult = {'ok': true};
    reauthInfo = {'needed': false, 'provider': 'google', 'ageSeconds': 10};
    deleteArgs.clear();
    reauthCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.instinct.relay/app'),
      (call) async {
        switch (call.method) {
          case 'needsReauth':
            return reauthInfo;
          case 'deleteAccountFully':
            deleteArgs.add(call.arguments as Map?);
            return deleteResult;
          case 'authSignInGoogle':
            reauthCalls.add(call.arguments as Map?);
            return {'ok': true};
          case 'authSignInEmail':
            reauthCalls.add(call.arguments as Map?);
            return {'ok': true};
          case 'authState':
            return {'signedIn': true, 'email': 'm@example.com'};
        }
        return null;
      },
    );
  });

  Future<void> pumpPage(WidgetTester t, {VoidCallback? onDeleted}) async {
    t.view.physicalSize = const Size(900, 3600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(DeleteAccountPage(onDeleted: onDeleted ?? () {})));
    await t.pump(const Duration(milliseconds: 200));
  }

  testWidgets('typed confirm gates the red button; fresh sign-in deletes directly', (t) async {
    var deleted = false;
    await pumpPage(t, onDeleted: () => deleted = true);
    final btn = t.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'حذف حسابي نهائياً'));
    expect(btn.onPressed, isNull);
    await t.enterText(find.byType(TextField).first, 'حذف');
    await t.pump();
    await t.tap(find.text('حذف حسابي نهائياً'));
    await t.pump(const Duration(milliseconds: 300));
    expect(deleteArgs, hasLength(1));
    expect(deleteArgs.first!['keepModels'], false);
    expect(find.text('تم حذف حسابك'), findsOneWidget);
    await t.tap(find.text('العودة للبداية'));
    await t.pump();
    expect(deleted, isTrue);
  });

  testWidgets('keep-models checkbox travels with the call', (t) async {
    await pumpPage(t);
    await t.tap(find.text('الاحتفاظ بالنماذج المنزّلة على الجهاز'));
    await t.pump();
    await t.enterText(find.byType(TextField).first, 'حذف');
    await t.pump();
    await t.tap(find.text('حذف حسابي نهائياً'));
    await t.pump(const Duration(milliseconds: 300));
    expect(deleteArgs.first!['keepModels'], true);
  });

  testWidgets('old google sign-in shows re-auth step first', (t) async {
    reauthInfo = {'needed': true, 'provider': 'google', 'ageSeconds': 3600};
    await pumpPage(t);
    await t.enterText(find.byType(TextField).first, 'حذف');
    await t.pump();
    await t.tap(find.text('حذف حسابي نهائياً'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('إعادة الدخول عبر Google'), findsOneWidget);
    expect(deleteArgs, isEmpty);
    await t.tap(find.text('إعادة الدخول عبر Google'));
    await t.pump(const Duration(milliseconds: 300));
    expect(deleteArgs, hasLength(1));
    expect(reauthCalls.single!['mode'], 'reauth');
    expect(find.text('تم حذف حسابك'), findsOneWidget);
  });

  testWidgets('server failure shows nothing-lost message and retry', (t) async {
    deleteResult = {'ok': false, 'stage': 'server', 'error': 'network'};
    await pumpPage(t);
    await t.enterText(find.byType(TextField).first, 'حذف');
    await t.pump();
    await t.tap(find.text('حذف حسابي نهائياً'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('لم تُفقد بياناتك'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    // Retry succeeds on second call.
    deleteResult = {'ok': true};
    await t.tap(find.text('إعادة المحاولة'));
    await t.pump(const Duration(milliseconds: 300));
    expect(deleteArgs, hasLength(2));
    expect(find.text('تم حذف حسابك'), findsOneWidget);
  });

  testWidgets('auth-stage failure offers server-deleted sign-out-only retry', (t) async {
    deleteResult = {'ok': false, 'stage': 'auth', 'error': 'requires-recent-login'};
    await pumpPage(t);
    await t.enterText(find.byType(TextField).first, 'حذف');
    await t.pump();
    await t.tap(find.text('حذف حسابي نهائياً'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('تبقّى إغلاق الحساب على هذا الجهاز فقط'), findsOneWidget);
  });

  testWidgets('password provider re-auths via email, delete carries no password', (t) async {
    reauthInfo = {'needed': true, 'provider': 'password', 'ageSeconds': 3600};
    deleteResult = {'ok': true};
    await pumpPage(t);
    await t.enterText(find.byType(TextField).first, 'حذف');
    await t.pump();
    await t.tap(find.text('حذف حسابي نهائياً'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('كلمة المرور'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'secret123');
    await t.pump();
    await t.tap(find.text('تأكيد وبدء الحذف'));
    await t.pump(const Duration(milliseconds: 300));
    expect(reauthCalls.single!['mode'], 'reauth');
    expect(reauthCalls.single!['email'], 'm@example.com');
    expect(reauthCalls.single!['password'], 'secret123');
    expect(deleteArgs, hasLength(1));
    expect(deleteArgs.first!.containsKey('password'), isFalse);
    expect(deleteArgs.first!['keepModels'], false);
    expect(find.text('تم حذف حسابك'), findsOneWidget);
  });
}
