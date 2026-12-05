import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/games/move_parse.dart';

void main() {
  test('parseXoMove: tagged, row/col, loose, bare', () {
    expect(parseXoMove('<<move 5>>'), 4);
    expect(parseXoMove('<<MOVE 9>>'), 8);
    expect(parseXoMove('<<move 2,3>>'), 5);
    expect(parseXoMove('<<move 1,1>>'), 0);
    expect(parseXoMove('I play move: 3'), 2);
    expect(parseXoMove('cell 7'), 6);
    expect(parseXoMove('7'), 6);
  });

  test('parseXoMove: rejects junk and out of range', () {
    expect(parseXoMove('<<move 0>>'), isNull);
    expect(parseXoMove('<<move 4,5>>'), isNull);
    expect(parseXoMove('no idea'), isNull);
    expect(parseXoMove(''), isNull);
    expect(parseXoMove('12'), isNull);
  });

  test('parseBingoPick: tagged, loose, bare', () {
    expect(parseBingoPick('<<pick 17>>', 25), 17);
    expect(parseBingoPick('pick: 3', 25), 3);
    expect(parseBingoPick('call 25', 25), 25);
    expect(parseBingoPick('9', 25), 9);
    expect(parseBingoPick('<<pick 26>>', 25), isNull);
    expect(parseBingoPick('<<pick 0>>', 25), isNull);
    expect(parseBingoPick('thinking...', 25), isNull);
  });
}
