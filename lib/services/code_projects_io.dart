import 'dart:io';

import 'code_agent.dart';
import 'code_workspace.dart';

/// Projects as sub-folders of a private [root]. Names are validated, so a
/// project can never point outside [root].
class DirCodeProjects implements CodeProjects {
  DirCodeProjects(this.root);
  final Directory root;

  @override
  Future<List<String>> list() async {
    if (!await root.exists()) return [];
    final out = <String>[];
    await for (final e in root.list(followLinks: false)) {
      if (e is Directory) {
        final n = e.path.split(Platform.pathSeparator).last;
        if (validProjectName(n)) out.add(n);
      }
    }
    out.sort();
    return out;
  }

  @override
  Future<CodeStore> open(String name) async {
    if (!validProjectName(name)) throw ArgumentError('bad name');
    final d = Directory('${root.path}/$name');
    await d.create(recursive: true);
    return DirCodeStore(d);
  }
}
