import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/screens/games/bingo_page.dart';
import 'package:instinct_relay/services/game_points.dart';
import 'package:instinct_relay/services/games/games_voice.dart';
import 'package:instinct_relay/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RecordingVoice extends GamesVoice {
  final List<String> said = [];
  @override
  Future<bool> say(String text, {String locale = 'en-US'}) async {
    said.add('$locale:$text');
    return true;
  }
}

Future<GamePoints> mkPoints() async {
  SharedPreferences.setMockInitialValues({});
  final p = GamePoints();
  await p.load();
  return p;
}

void main() {
  testWidgets('setup shows honest caller text and starts a game', (t) async {
    final points = await mkPoints();
    final voice = RecordingVoice();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: BingoPage(points: points, voice: voice),
      ),
    );
    expect(find.byKey(const Key('bingo_honesty')), findsOneWidget);
    expect(find.text('بطيء'), findsOneWidget);
    expect(find.text('عادي'), findsOneWidget);
    expect(find.text('سريع'), findsOneWidget);
    expect(find.textContaining('فينكس ينادي'), findsWidgets);
    await t.tap(find.byKey(const Key('bingo_start')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('bingo_card_0')), findsOneWidget);
    // the caller announced the first number
    expect(voice.said, isNotEmpty);
    expect(voice.said.first, matches(RegExp(r'^en-US:[BINGO] \d+$')));
    await t.tap(find.byKey(const Key('bingo_quit')));
    await t.pump();
  });

  testWidgets('multi-card: 3 cards render in a grid', (t) async {
    final points = await mkPoints();
    final voice = RecordingVoice();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: BingoPage(points: points, voice: voice),
      ),
    );
    expect(find.text('عدد بطاقاتك:'), findsOneWidget);
    await t.tap(find.byKey(const Key('bingo_cards_3')));
    await t.pump();
    await t.tap(find.byKey(const Key('bingo_start')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('bingo_card_$i')), findsOneWidget);
    }
    await t.tap(find.byKey(const Key('bingo_quit')));
    await t.pump();
  });

  testWidgets('caller keeps drawing and recent balls show', (t) async {
    final points = await mkPoints();
    final voice = RecordingVoice();
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [RelayPalette.dark]),
        home: BingoPage(points: points, voice: voice),
      ),
    );
    await t.tap(find.byKey(const Key('bingo_start')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 3600));
    await t.pump(const Duration(milliseconds: 3600));
    expect(voice.said.length, greaterThanOrEqualTo(3));
    await t.drag(find.byType(ListView).last, const Offset(0, -400));
    await t.pump();
    expect(find.byKey(const Key('bingo_claim')), findsOneWidget);
    await t.tap(find.byKey(const Key('bingo_quit')));
    await t.pump();
  });
}
