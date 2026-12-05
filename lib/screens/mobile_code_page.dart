import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/code_workspace.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

const _kw = {
  'import',
  'class',
  'const',
  'final',
  'return',
  'function',
  'let',
  'var',
  'if',
  'else',
  'void',
  'new',
  'for',
  'while',
  'async',
  'await',
  'extends',
  'static',
  'def',
  'in',
  'true',
  'false',
  'null',
  'int',
  'String',
  'bool',
};

/// Controller that paints syntax colours inside the editable field.
class CodeEditingController extends TextEditingController {
  CodeEditingController({super.text, required this.palette});
  RelayPalette palette;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = (style ?? const TextStyle()).copyWith(color: palette.ink);
    final spans = <InlineSpan>[];
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      spans.addAll(highlightLine(lines[i], base, palette));
      if (i < lines.length - 1) spans.add(TextSpan(text: '\n', style: base));
    }
    return TextSpan(style: base, children: spans);
  }
}

/// Keeps every character (same length as input) so the cursor stays right.
List<TextSpan> highlightLine(String line, TextStyle base, RelayPalette p) {
  final cm = line.indexOf('//');
  final hash = line.trimLeft().startsWith('#');
  if (hash || (cm >= 0 && !line.substring(0, cm).contains(RegExp('[\'"]')))) {
    final at = hash ? 0 : cm;
    return [
      if (at > 0) ...highlightLine(line.substring(0, at), base, p),
      TextSpan(
        text: line.substring(at),
        style: base.copyWith(color: p.muted, fontStyle: FontStyle.italic),
      ),
    ];
  }
  final out = <TextSpan>[];
  final re = RegExp(
    '(\'[^\'\n]*\'?|"[^"\n]*"?|[A-Za-z_][A-Za-z0-9_]*|\\d+|\\s+|.)',
  );
  for (final m in re.allMatches(line)) {
    final t = m.group(0)!;
    Color? c;
    if (t.startsWith("'") || t.startsWith('"')) {
      c = const Color(0xFFE6B450);
    } else if (_kw.contains(t)) {
      c = const Color(0xFFC792EA);
    } else if (RegExp(r'^[A-Z]').hasMatch(t)) {
      c = const Color(0xFF4FC3F7);
    } else if (RegExp(r'^\d+$').hasMatch(t)) {
      c = const Color(0xFFF78C6C);
    }
    out.add(
      TextSpan(
        text: t,
        style: c == null ? base : base.copyWith(color: c),
      ),
    );
  }
  return out;
}

String codeLanguage(String path) {
  final e = path.contains('.') ? path.split('.').last.toLowerCase() : '';
  return switch (e) {
    'dart' => 'Dart',
    'js' => 'JavaScript',
    'py' => 'Python',
    'html' => 'HTML',
    'css' => 'CSS',
    'json' => 'JSON',
    'md' => 'Markdown',
    _ => 'Text',
  };
}

class _Doc {
  _Doc(this.path, String text, RelayPalette p)
    : saved = text,
      text0 = text,
      ctrl = CodeEditingController(text: text, palette: p);
  final String path;
  String saved;
  final CodeEditingController ctrl;
  final FocusNode focus = FocusNode();
  void dispose() {
    ctrl.dispose();
    focus.dispose();
  }

  final List<String> undo = [];
  late String last = text0;
  bool undoing = false;
  String text0 = '';
  String find = '';
  bool showFind = false;
  bool get dirty => ctrl.text != saved;
}

/// Phase 1 of "موبايل كود": file list + editor. No AI, no run, no Git yet.
class MobileCodePage extends StatefulWidget {
  const MobileCodePage({
    super.key,
    required this.store,
    this.onBack,
    this.onOpenAi,
    this.projectName = 'مشروعي',
  });
  final CodeStore store;
  final VoidCallback? onBack;
  final VoidCallback? onOpenAi;
  final String projectName;

  @override
  State<MobileCodePage> createState() => _MobileCodePageState();
}

class _MobileCodePageState extends State<MobileCodePage> {
  List<String> _files = [];
  final List<_Doc> _docs = [];
  int _active = -1;
  bool _showFiles = true;
  bool _loading = true;
  String? _err;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    for (final d in _docs) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final l = await widget.store.list();
      if (!mounted) return;
      setState(() {
        _files = l;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _err = 'تعذّر قراءة مجلد المشروع';
      });
    }
  }

  void _toast(String m) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(m)));

  Future<void> _open(String path) async {
    final i = _docs.indexWhere((d) => d.path == path);
    if (i >= 0) {
      setState(() {
        _active = i;
        _showFiles = false;
      });
      _focusSoon(_docs[i]);
      return;
    }
    try {
      final t = await widget.store.read(path);
      if (!mounted) return;
      final d = _Doc(path, t, context.palette);
      d.ctrl.addListener(() {
        if (!d.undoing && d.ctrl.text != d.last) {
          d.undo.add(d.last);
          if (d.undo.length > 100) d.undo.removeAt(0);
        }
        d.last = d.ctrl.text;
        if (mounted) setState(() {});
      });
      setState(() {
        _docs.add(d);
        _active = _docs.length - 1;
        _showFiles = false;
      });
      _focusSoon(d);
    } catch (_) {
      _toast('ما قدرت أفتح الملف (كبير أو غير نصي)');
    }
  }

  void _focusSoon(_Doc d) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_showFiles && _docs.contains(d)) {
        d.focus.requestFocus();
      }
    });
  }

  void _showKeyboard(_Doc d) {
    d.focus.requestFocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  Future<void> _save() async {
    if (_active < 0) return;
    final d = _docs[_active];
    try {
      await widget.store.write(d.path, d.ctrl.text);
      setState(() => d.saved = d.ctrl.text);
      _toast('انحفظ ${d.path}');
    } catch (_) {
      _toast('تعذّر الحفظ');
    }
  }

  void _undo() {
    if (_active < 0) return;
    final d = _docs[_active];
    if (d.undo.isEmpty) return;
    final t = d.undo.removeLast();
    d.undoing = true;
    d.ctrl.value = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
    d.undoing = false;
  }

  Future<void> _close(int i) async {
    final d = _docs[i];
    if (d.dirty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('تغييرات غير محفوظة'),
          content: Text('تسكّر ${d.path} بدون حفظ؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('رجوع'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('سكّر'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() {
      _docs.removeAt(i).dispose();
      _active = _docs.isEmpty
          ? -1
          : (_active >= _docs.length ? _docs.length - 1 : _active);
      if (_docs.isEmpty) _showFiles = true;
    });
  }

  Future<String?> _ask(String title, {String initial = ''}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: c,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'lib/main.dart'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('تمام'),
          ),
        ],
      ),
    );
  }

  Future<void> _newFile() async {
    final raw = await _ask('ملف جديد');
    if (raw == null) return;
    final p = cleanCodePath(raw);
    if (p == null) return _toast('اسم غير صالح');
    if (_files.contains(p)) return _toast('الملف موجود');
    try {
      await widget.store.write(p, '');
    } catch (e) {
      _toast('تعذّر إنشاء الملف في مجلد المشروع');
      return;
    }
    await _refresh();
    await _open(p);
  }

  Future<void> _rename(String path) async {
    final raw = await _ask('إعادة تسمية', initial: path);
    if (raw == null) return;
    final p = cleanCodePath(raw);
    if (p == null) return _toast('اسم غير صالح');
    if (_files.contains(p)) return _toast('الاسم مستخدم');
    final i = _docs.indexWhere((d) => d.path == path);
    if (i >= 0 && _docs[i].dirty) return _toast('احفظ الملف أول');
    if (i >= 0) {
      _docs.removeAt(i).dispose();
      _active = _docs.isEmpty ? -1 : 0;
    }
    await widget.store.rename(path, p);
    await _refresh();
  }

  Future<void> _delete(String path) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف الملف'),
        content: Text('تحذف $path نهائياً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('احذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final i = _docs.indexWhere((d) => d.path == path);
    if (i >= 0) {
      _docs.removeAt(i).dispose();
      _active = _docs.isEmpty ? -1 : 0;
    }
    await widget.store.delete(path);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'موبايل كود',
          subtitle: 'مشروع: ${widget.projectName}',
          leading: RoundBackButton(onTap: widget.onBack ?? () {}),
        ),
        Expanded(child: _showFiles || _active < 0 ? _fileList(p) : _editor(p)),
        _nav(p),
      ],
    );
  }

  Widget _nav(RelayPalette p) {
    Widget item(IconData ic, String t, bool on, VoidCallback f) => Expanded(
      child: GestureDetector(
        key: Key('mc_nav_$t'),
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: on ? p.mintSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(ic, color: on ? p.emerald : p.muted, size: 22),
              Text(
                t,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: on ? p.emerald : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Row(
        children: [
          item(Icons.code_rounded, 'المحرر', !(_showFiles || _active < 0), () {
            if (_active >= 0) setState(() => _showFiles = false);
          }),
          item(
            Icons.folder_open_rounded,
            'الملفات',
            _showFiles || _active < 0,
            () => setState(() => _showFiles = true),
          ),
          if (widget.onOpenAi != null)
            item(Icons.auto_awesome_rounded, 'المساعد', false, widget.onOpenAi!),
        ],
      ),
    );
  }

  Widget _fileList(RelayPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${_files.length} ملف · داخل مجلد التطبيق الخاص فقط',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ),
              FilledButton.icon(
                key: const Key('mc_new'),
                onPressed: _newFile,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('ملف جديد'),
              ),
            ],
          ),
        ),
        if (_err != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_err!, style: TextStyle(color: p.muted)),
          ),
        Expanded(
          child: _files.isEmpty
              ? Center(
                  child: Text(
                    'ما في ملفات بعد. اضغط "ملف جديد".',
                    style: TextStyle(color: p.muted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _files.length,
                  itemBuilder: (c, i) {
                    final f = _files[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.line),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          key: Key('mc_file_$f'),
                          dense: true,
                          leading: Icon(
                            Icons.description_outlined,
                            color: p.emerald,
                          ),
                          title: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                f,
                                style: TextStyle(
                                  color: p.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          subtitle: Text(
                            codeLanguage(f),
                            style: TextStyle(color: p.muted, fontSize: 11),
                          ),
                          onTap: () => _open(f),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) =>
                                v == 'r' ? _rename(f) : _delete(f),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'r',
                                child: Text('إعادة تسمية'),
                              ),
                              PopupMenuItem(value: 'd', child: Text('حذف')),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _editor(RelayPalette p) {
    final d = _docs[_active];
    final lines = '\n'.allMatches(d.ctrl.text).length + 1;
    final sel = d.ctrl.selection;
    var row = 1, col = 1;
    if (sel.isValid && sel.baseOffset <= d.ctrl.text.length) {
      final before = d.ctrl.text.substring(0, sel.baseOffset);
      row = '\n'.allMatches(before).length + 1;
      col = sel.baseOffset - (before.lastIndexOf('\n') + 1) + 1;
    }
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12.5,
      height: 1.5,
      color: p.ink,
    );
    return Column(
      children: [
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (var i = 0; i < _docs.length; i++)
                GestureDetector(
                  onTap: () => setState(() => _active = i),
                  child: Container(
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    padding: const EdgeInsets.only(left: 6, right: 10),
                    decoration: BoxDecoration(
                      color: i == _active ? p.mintSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: i == _active ? p.emerald : p.line,
                      ),
                    ),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => _close(i),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              Icons.close_rounded,
                              size: 14,
                              color: p.muted,
                            ),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '${_docs[i].path.split('/').last}${_docs[i].dirty ? ' ●' : ''}',
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (d.showFind) _findBar(p, d),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: p.isDark
                  ? const Color(0xFF0B1512)
                  : const Color(0xFFF4F8F6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: GestureDetector(
                    // The whole box is a tap target, not just the text line.
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (!d.focus.hasFocus) {
                        d.ctrl.selection = TextSelection.collapsed(
                          offset: d.ctrl.text.length,
                        );
                      }
                      _showKeyboard(d);
                    },
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (box.maxHeight - 20).clamp(0, 100000),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 38,
                            child: Text(
                              List.generate(
                                lines,
                                (i) => '${i + 1}',
                              ).join('\n'),
                              textAlign: TextAlign.right,
                              style: mono.copyWith(
                                color: p.muted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: IntrinsicWidth(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minWidth: (box.maxWidth - 60).clamp(
                                      240,
                                      100000,
                                    ),
                                  ),
                                  child: TextField(
                                    key: const Key('mc_editor'),
                                    controller: d.ctrl,
                                    focusNode: d.focus,
                                    maxLines: null,
                                    style: mono,
                                    keyboardType: TextInputType.multiline,
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    textDirection: TextDirection.ltr,
                                    scrollPadding: const EdgeInsets.only(
                                      bottom: 120,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.only(
                                        right: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('mc_save'),
                  onPressed: d.dirty ? _save : null,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('حفظ'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const Key('mc_findbtn'),
                onPressed: () => setState(() => d.showFind = !d.showFind),
                icon: const Icon(Icons.search_rounded, size: 18),
                label: const Text('بحث'),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const Key('mc_keyboard'),
                tooltip: 'إظهار الكيبورد',
                onPressed: () => _showKeyboard(d),
                icon: const Icon(Icons.keyboard_alt_outlined),
              ),
              OutlinedButton.icon(
                key: const Key('mc_undo'),
                onPressed: _undoStack(d) ? _undo : null,
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: const Text('تراجع'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            'سطر $row · عمود $col · UTF-8 · ${codeLanguage(d.path)}',
            style: TextStyle(color: p.muted, fontSize: 11.5),
          ),
        ),
      ],
    );
  }

  int _matches(_Doc d) =>
      d.find.isEmpty ? 0 : d.find.allMatches(d.ctrl.text).length;

  void _next(_Doc d) {
    if (d.find.isEmpty) return;
    final t = d.ctrl.text;
    var from = d.ctrl.selection.isValid ? d.ctrl.selection.end : 0;
    if (from > t.length) from = 0;
    var i = t.indexOf(d.find, from);
    if (i < 0) i = t.indexOf(d.find);
    if (i < 0) return;
    d.ctrl.selection = TextSelection(
      baseOffset: i,
      extentOffset: i + d.find.length,
    );
  }

  Widget _findBar(RelayPalette p, _Doc d) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('mc_find'),
            onChanged: (v) => setState(() => d.find = v),
            onSubmitted: (_) => _next(d),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'ابحث في الملف',
              suffixText: '${_matches(d)}',
            ),
          ),
        ),
        IconButton(
          key: const Key('mc_findnext'),
          onPressed: () => _next(d),
          icon: const Icon(Icons.arrow_downward_rounded),
        ),
      ],
    ),
  );

  bool _undoStack(_Doc d) => d.undo.isNotEmpty;
}
