import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/quran_audio_panel.dart';
import 'package:instinct_relay/services/quran_timings.dart';
import 'package:instinct_relay/services/quran_audio.dart';

void main() {
  testWidgets(
    'verified track seeks to saved ayah, changes speed and stays mounted',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      const mediaName = 'com.instinct.relay/quran_media';
      var offline = false;
      final mediaCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(const MethodChannel(mediaName), (
        call,
      ) async {
        mediaCalls.add(call);
        return null;
      });
      Future<void> systemCommand(
        String method,
        int owner, [
        int? target,
      ]) async {
        await messenger.handlePlatformMessage(
          mediaName,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, {
              'owner': owner,
              if (target != null) 'position': target,
            }),
          ),
          (_) {},
        );
      }

      String? eventChannel;
      int position = 0;
      var mockDuration = 21708;
      void event(String name, [Object? value]) {
        messenger.handlePlatformMessage(
          eventChannel!,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'event': name,
            'value': value,
          }),
          (_) {},
        );
      }

      for (final channel in [
        'xyz.luan/audioplayers.global',
        'xyz.luan/audioplayers.global/events',
        'xyz.luan/audioplayers',
        'com.instinct.relay/app',
      ]) {
        messenger.setMockMethodCallHandler(MethodChannel(channel), (
          call,
        ) async {
          if (call.method == 'quranAudioNetwork')
            return offline ? 'offline' : 'online';
          if (call.method == 'create') {
            final id = (call.arguments as Map)['playerId'];
            eventChannel = 'xyz.luan/audioplayers/events/$id';
            messenger.setMockMethodCallHandler(
              MethodChannel(eventChannel!),
              (_) async => null,
            );
          }
          if (call.method == 'setSourceUrl') event('audio.onPrepared', true);
          if (call.method == 'getDuration') return mockDuration;
          if (call.method == 'getCurrentPosition') return position;
          if (call.method == 'seek') {
            position = (call.arguments as Map)['position'] as int;
            event('audio.onSeekComplete');
          }
          calls.add(call);
          return null;
        });
      }
      final key = GlobalKey<QuranAudioPanelState>();
      final observed = <int?>[];
      final listening = <(int, String)>[];
      var expanded = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return QuranAudioPanel(
                  key: key,
                  surah: 112,
                  surahName: 'الإخلاص',
                  verseCount: 4,
                  initialAyah: 3,
                  initialReciter: QuranReciter.catalog.first,
                  onListeningAyah: (ayah, reciter) =>
                      listening.add((ayah, reciter.slug)),
                  expanded: expanded,
                  onToggle: () => setState(() => expanded = !expanded),
                  onSaveAyah: (_) {},
                  onAyah: observed.add,
                  loadOnline: (reciter, surah, count) async =>
                      validateQuranTiming(
                        reciter,
                        surah,
                        count,
                        {
                          'surah': 112,
                          'duration_ms': 22000,
                          'files': {
                            'original': {
                              'url': 'https://server8.mp3quran.net/afs/112.mp3',
                            },
                          },
                        },
                        {
                          'surah': 112,
                          'complete': true,
                          'ayahs': [
                            [0, 233, 7110],
                            [1, 7200, 9710],
                            [2, 10290, 12310],
                            [3, 12960, 15576],
                            [4, 16060, 20610],
                          ],
                        },
                      ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('تشغيل'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(position, 12960);
      expect(find.text('0:21'), findsOneWidget);
      expect(find.text('0:12'), findsOneWidget);
      expect(key.currentState!.canSeekAyah, isTrue);
      expect(observed, contains(3));
      final mediaUpdate = mediaCalls.lastWhere(
        (call) => call.method == 'update',
      );
      final mediaData = mediaUpdate.arguments as Map;
      final owner = mediaData['owner'] as int;
      expect(mediaData['title'], 'سورة الإخلاص');
      expect(mediaData['playing'], isTrue);
      expect(mediaData['duration'], 21708);
      await systemCommand('pause', owner + 1);
      await tester.pump();
      expect(find.byTooltip('إيقاف مؤقت'), findsOneWidget);
      position = 13089;
      await systemCommand('pause', owner);
      await tester.pump();
      expect(find.byTooltip('تشغيل'), findsOneWidget);
      expect((mediaCalls.last.arguments as Map)['playing'], isFalse);
      expect((mediaCalls.last.arguments as Map)['position'], 13089);
      expect(listening, [(3, 'mishary-alafasy')]);
      final mediaSeek = systemCommand('seek', owner, 10400);
      await tester.pump();
      await mediaSeek;
      await tester.pump();
      expect(position, 10400);
      expect(observed.last, 2);
      expect(listening.map((v) => v.$1), [3]);
      await systemCommand('play', owner);
      await tester.pump();
      expect(find.byTooltip('إيقاف مؤقت'), findsOneWidget);
      final seek = key.currentState!.seekAyah(4);
      await tester.pump();
      await seek;
      expect(position, 16060);
      await tester.tap(find.byTooltip('طي أدوات التلاوة'));
      await tester.pump();
      expect(calls.where((c) => c.method == 'create'), hasLength(1));
      expect(find.byTooltip('إيقاف مؤقت'), findsOneWidget);
      expect(find.byTooltip('سرعة التلاوة'), findsOneWidget);
      await tester.tap(find.byTooltip('خيارات التلاوة'));
      await tester.pump();
      await tester.tap(find.byTooltip('سرعة التلاوة'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('1.25×'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(calls.any((c) => c.method == 'setPlaybackRate'), isTrue);
      expect((mediaCalls.last.arguments as Map)['rate'], 1.25);
      await systemCommand('stop', owner);
      await tester.pump();
      expect(mediaCalls.last.method, 'clear');
      expect(listening.map((v) => v.$1), containsAllInOrder([3, 2, 4]));
      final beforeInvalid = listening.length;
      mockDuration = 39000;
      await tester.tap(find.byTooltip('تشغيل'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 235));
      expect(key.currentState!.canSeekAyah, isFalse);
      expect(listening, hasLength(beforeInvalid));
      await systemCommand('stop', owner);
      await tester.pump();
      expect(find.byTooltip('تشغيل'), findsOneWidget);
      offline = true;
      final starts = calls.where((c) => c.method == 'setSourceUrl').length;
      await tester.tap(find.byTooltip('تشغيل'));
      await tester.pumpAndSettle();
      expect(calls.where((c) => c.method == 'setSourceUrl').length, starts);
      expect(find.text('غير منزّلة · البث يحتاج إنترنت'), findsOneWidget);
      expect(find.textContaining('ما في اتصال'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
