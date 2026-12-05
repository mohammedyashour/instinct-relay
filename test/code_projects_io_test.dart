import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:instinct_relay/services/code_projects_io.dart';

void main() {
  test('DirCodeProjects: create, write, list, no escape', () async {
    final root = await Directory.systemTemp.createTemp('codeproj');
    final p = DirCodeProjects(Directory('${root.path}/projects'));
    expect(await p.list(), isEmpty);
    final s = await p.open('demo');
    await s.write('lib/a.dart', 'x');
    expect(await p.list(), ['demo']);
    expect(await s.list(), ['lib/a.dart']);
    expect(() => p.open('../evil'), throwsArgumentError);
    expect(() => s.write('../../x', 'y'), throwsArgumentError);
    await root.delete(recursive: true);
  });
}
