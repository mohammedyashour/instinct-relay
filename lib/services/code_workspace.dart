import 'dart:io';

/// Storage for the "موبايل كود" editor. Private app folder only.
abstract class CodeStore {
  Future<List<String>> list();
  Future<String> read(String path);
  Future<void> write(String path, String content);
  Future<void> delete(String path);
  Future<void> rename(String from, String to);
}

const int kMaxCodeFileBytes = 512 * 1024;

/// Returns a clean relative path ('a/b.dart') or null when unsafe.
String? cleanCodePath(String raw) {
  final s = raw.trim().replaceAll('\\', '/');
  if (s.isEmpty || s.startsWith('/') || s.contains('\u0000')) return null;
  final parts = s.split('/').where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return null;
  for (final p in parts) {
    if (p == '.' || p == '..' || p.startsWith('.') && p.length == 1) return null;
  }
  return parts.join('/');
}

class MemoryCodeStore implements CodeStore {
  MemoryCodeStore([Map<String, String>? seed]) : _files = {...?seed};
  final Map<String, String> _files;

  @override
  Future<List<String>> list() async => (_files.keys.toList()..sort());
  @override
  Future<String> read(String path) async {
    final v = _files[path];
    if (v == null) throw FileSystemException('not found', path);
    return v;
  }

  @override
  Future<void> write(String path, String content) async {
    if (cleanCodePath(path) != path) throw ArgumentError('bad path');
    if (content.length > kMaxCodeFileBytes) throw ArgumentError('too big');
    _files[path] = content;
  }

  @override
  Future<void> delete(String path) async => _files.remove(path);
  @override
  Future<void> rename(String from, String to) async {
    if (cleanCodePath(to) != to) throw ArgumentError('bad path');
    if (_files.containsKey(to)) throw ArgumentError('exists');
    final v = _files.remove(from);
    if (v != null) _files[to] = v;
  }
}

/// Real folder store. [root] must be inside the app's private storage
/// (Backend supplies it). Paths can never leave [root].
class DirCodeStore implements CodeStore {
  DirCodeStore(this.root);
  final Directory root;

  File _f(String path) {
    final c = cleanCodePath(path);
    if (c == null || c != path) throw ArgumentError('bad path');
    return File('${root.path}/$c');
  }

  @override
  Future<List<String>> list() async {
    if (!await root.exists()) return [];
    final out = <String>[];
    final base = root.path.length + 1;
    await for (final e in root.list(recursive: true, followLinks: false)) {
      if (e is File) out.add(e.path.substring(base));
    }
    out.sort();
    return out;
  }

  @override
  Future<String> read(String path) async {
    final f = _f(path);
    if (await f.length() > kMaxCodeFileBytes) throw ArgumentError('too big');
    return f.readAsString();
  }

  @override
  Future<void> write(String path, String content) async {
    if (content.length > kMaxCodeFileBytes) throw ArgumentError('too big');
    final f = _f(path);
    await f.parent.create(recursive: true);
    await f.writeAsString(content, flush: true);
  }

  @override
  Future<void> delete(String path) async {
    final f = _f(path);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> rename(String from, String to) async {
    final a = _f(from), b = _f(to);
    if (await b.exists()) throw ArgumentError('exists');
    await b.parent.create(recursive: true);
    await a.rename(b.path);
  }
}
