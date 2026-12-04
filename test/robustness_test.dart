import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/safe_call.dart';
import 'package:instinct_relay/widgets/app_poller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('safeCall returns fallback on PlatformException', () async {
    final v = await safeCall<int>(
      () async => throw PlatformException(code: 'x'),
      7,
    );
    expect(v, 7);
  });

  testWidgets('AppPoller pauses in background and refreshes on resume', (t) async {
    var n = 0;
    final poller = AppPoller(const Duration(seconds: 1), () => n++);
    await t.pump(const Duration(seconds: 3));
    expect(n, 3);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 5));
    expect(n, 3);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(n, 4);
    poller.dispose();
  });
}
