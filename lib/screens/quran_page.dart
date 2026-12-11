import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/quran_text.dart';
import '../services/quran_bookmark.dart';
import '../widgets/quran_design.dart';
import '../widgets/ui_kit.dart';
import 'quran_audio_panel.dart';

class QuranPage extends StatefulWidget {
  const QuranPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  late final Future<List<QuranSurah>> _text = loadQuranText();
  String _query = '';
  bool _continuous = true;
  QuranBookmark? _bookmark;

  @override
  void initState() {
    super.initState();
    _loadBookmark();
  }

  Future<void> _loadBookmark() async {
    try {
      final bookmark = await QuranBookmark.read();
      if (mounted) setState(() => _bookmark = bookmark);
    } catch (_) {
      /* Reading remains available without bookmarks. */
    }
  }

  Future<void> _openSurah(QuranSurah surah, {int? ayah}) async {
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SurahReader(
          surah: surah,
          continuous: _continuous,
          initialAyah: ayah,
          onModeChanged: (value) => _continuous = value,
        ),
      ),
    );
    if (mounted) await _loadBookmark();
  }

  Future<void> _credits() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('مصادر المصحف'),
      content: const SelectionArea(
        child: Text(
          'نص القرآن بالرسم العثماني، إصدار 1.1، من مشروع تنزيل (Tanzil Project). '
          'النص محفوظ كما نشره المصدر دون تعديل.\nhttps://tanzil.net/\n\n'
          'أسماء السور: AlQuran Cloud.\nhttps://alquran.cloud/credits\n\n'
          'التلاوات من MP3Quran.net.\nhttps://www.mp3quran.net/privacy-en.html\n\n'
          'خط Amiri Quran من مشروع أميري، برخصة SIL Open Font License 1.1.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إغلاق'),
        ),
        TextButton(
          onPressed: () async {
            try {
              final opened = await const MethodChannel('com.instinct.relay/app')
                  .invokeMethod<bool>('openTanzil');
              if (opened == true) return;
            } catch (_) {
              // The source remains readable and selectable if no browser exists.
            }
            await Clipboard.setData(
              const ClipboardData(text: 'https://tanzil.net/'),
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم نسخ رابط المصدر')),
              );
            }
          },
          child: const Text('افتح موقع تنزيل'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: c.canvas,
        child: FutureBuilder<List<QuranSurah>>(
          future: _text,
          builder: (context, snapshot) {
            final surahs = findSurahs(snapshot.data ?? [], _query).toList();
            return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: QuranHero(
                      onBack: widget.onBack,
                      onCredits: _credits,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: TextField(
                      onChanged: (value) => setState(() => _query = value),
                      style: TextStyle(color: c.ink),
                      decoration: InputDecoration(
                        fillColor: c.paper,
                        filled: true,
                        labelText: 'ابحث باسم السورة أو رقمها',
                        labelStyle: TextStyle(color: c.secondary),
                        prefixIconColor: c.gold,
                        prefixIcon: const Icon(Icons.search),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: c.rule),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_bookmark case final saved?
                    when snapshot.hasData &&
                        saved.ayah <=
                            snapshot.data![saved.surah - 1].verses.length)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: Card(
                        child: ListTile(
                          key: const Key('quran-continue'),
                          leading: const Icon(Icons.bookmark),
                          title: const Text('تابع القراءة'),
                          subtitle: Text(
                            '${snapshot.data![saved.surah - 1].name} · آية ${_arabicNumber(saved.ayah)}',
                          ),
                          onTap: () => _openSurah(
                            snapshot.data![saved.surah - 1],
                            ayah: saved.ayah,
                          ),
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(21, 14, 21, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _query.isEmpty ? 'فهرس السور' : 'نتائج البحث',
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (snapshot.hasData)
                          Text(
                            '${_arabicNumber(surahs.length)} سورة',
                            style: TextStyle(color: c.secondary, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ),
                if (snapshot.hasError || !snapshot.hasData || surahs.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: snapshot.hasError
                          ? const Text('تعذّر فتح نص المصحف')
                          : !snapshot.hasData
                          ? const CircularProgressIndicator()
                          : const Text('لم يُعثر على سورة بهذا الاسم'),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverList.separated(
                      itemCount: surahs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, i) {
                        final surah = surahs[i];
                        return Material(
                          color: c.paper,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: c.rule),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 13,
                            ),
                            leading: Container(
                              width: 43,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: c.badge,
                                border: Border.all(
                                  color: c.gold.withValues(alpha: .55),
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _arabicNumber(surah.number),
                                style: TextStyle(
                                  color: c.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              surah.name,
                              style: TextStyle(
                                fontFamily: 'AmiriQuran',
                                fontSize: 24,
                                color: c.ink,
                              ),
                            ),
                            subtitle: Text(
                              '${_arabicNumber(surah.verses.length)} آية',
                              style: TextStyle(color: c.secondary),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: c.secondary,
                            ),
                            onTap: () => _openSurah(surah),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

String _arabicNumber(int number) => number
    .toString()
    .split('')
    .map((char) => '٠١٢٣٤٥٦٧٨٩'[int.parse(char)])
    .join();

class _SurahReader extends StatefulWidget {
  const _SurahReader({
    required this.surah,
    required this.continuous,
    required this.onModeChanged,
    this.initialAyah,
  });
  final QuranSurah surah;
  final bool continuous;
  final ValueChanged<bool> onModeChanged;
  final int? initialAyah;

  @override
  State<_SurahReader> createState() => _SurahReaderState();
}

class _SurahReaderState extends State<_SurahReader> {
  late bool _continuous = widget.continuous;

  QuranSurah get surah => widget.surah;
  late final _anchors = List.generate(surah.verses.length, (_) => GlobalKey());
  bool _audioExpanded = false;
  final _audioKey = GlobalKey<QuranAudioPanelState>();
  int? _activeAyah;
  int? _markedAyah;

  @override
  void initState() {
    super.initState();
    _markedAyah = widget.initialAyah;
    final initial = _markedAyah;
    if (initial != null)
      WidgetsBinding.instance.addPostFrameCallback((_) => _jump(initial));
  }

  void _jump(int verse) {
    if (!mounted || verse < 1 || verse > _anchors.length) return;
    final target = _anchors[verse - 1].currentContext;
    if (target != null) Scrollable.ensureVisible(target, alignment: .16);
  }

  Future<void> _saveAyah(int ayah) async {
    try {
      await QuranBookmark(surah.number, ayah).save();
      if (!mounted) return;
      setState(() => _markedAyah = ayah);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ الآية ${_arabicNumber(ayah)}')),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذّر حفظ موضع القراءة')));
    }
  }

  Future<void> _pickAyah({required bool save}) async {
    final value = await showDialog<int>(
      context: context,
      builder: (dialog) {
        int verse = _activeAyah ?? _markedAyah ?? 1;
        return StatefulBuilder(
          builder: (ctx, setDialog) => AlertDialog(
            title: Text(save ? 'احفظ موضع القراءة' : 'انتقل إلى آية'),
            content: DropdownButton<int>(
              value: verse,
              isExpanded: true,
              items: [
                for (var i = 1; i <= surah.verses.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text('آية ${_arabicNumber(i)}'),
                  ),
              ],
              onChanged: (n) {
                if (n != null) setDialog(() => verse = n);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('إلغاء'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, verse),
                child: Text(save ? 'حفظ' : 'انتقل'),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || value == null) return;
    if (save) {
      await _saveAyah(value);
    } else {
      _jump(value);
      await _audioKey.currentState?.seekAyah(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    final first = surah.openingDisplay;
    final hasOpening = first.opening.isNotEmpty;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: c.deep,
          foregroundColor: c.cream,
          toolbarHeight: 68,
          iconTheme: IconThemeData(color: c.cream),
          title: Text(
            surah.name,
            style: TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: 27,
              color: c.cream,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'انتقل إلى آية',
              icon: const Icon(Icons.format_list_numbered_rounded),
              onPressed: () => _pickAyah(save: false),
            ),
            IconButton(
              tooltip: 'احفظ موضع القراءة',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: () => _pickAyah(save: true),
            ),
          ],
        ),
        backgroundColor: c.canvas,
        body: SafeArea(
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: c.paper,
                  border: Border(bottom: BorderSide(color: c.rule)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(
                            fontFamily: 'Cairo',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? c.deep
                              : c.paper,
                        ),
                        foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? c.cream
                              : c.ink,
                        ),
                        side: WidgetStatePropertyAll(BorderSide(color: c.rule)),
                      ),
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('آية آية'),
                          icon: Icon(Icons.view_agenda_outlined, size: 18),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('قراءة متصلة'),
                          icon: Icon(Icons.subject_rounded, size: 18),
                        ),
                      ],
                      selected: {_continuous},
                      onSelectionChanged: (values) {
                        final mode = values.single;
                        setState(() => _continuous = mode);
                        widget.onModeChanged(mode);
                      },
                    ),
                  ),
                ),
              ),
              Expanded(
                child: RelayBackdrop(
                  child: _continuous
                      ? _flow(c, first)
                      : _cards(c, first, hasOpening),
                ),
              ),
              Material(
                color: c.paper,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: c.rule)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 3, 12, 6),
                    child: QuranAudioPanel(
                      key: _audioKey,
                      surah: surah.number,
                      surahName: surah.name,
                      verseCount: surah.verses.length,
                      initialAyah: widget.initialAyah,
                      expanded: _audioExpanded,
                      onToggle: () =>
                          setState(() => _audioExpanded = !_audioExpanded),
                      onAyah: (ayah) {
                        if (mounted) setState(() => _activeAyah = ayah);
                      },
                      onSaveAyah: _saveAyah,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _textStyle(QuranColors c) => TextStyle(
    fontFamily: 'AmiriQuran',
    fontSize: 30,
    height: 1.95,
    color: c.ink,
  );

  Widget _opening(QuranColors c, String text) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
    decoration: BoxDecoration(
      color: c.badge,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: c.rule),
    ),
    child: Text(
      text,
      key: const Key('quran-opening'),
      textAlign: TextAlign.center,
      style: _textStyle(c),
    ),
  );

  Widget _flow(QuranColors c, ({String opening, String firstVerse}) first) =>
      ListView(
        key: const PageStorageKey('quran-flow'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          if (first.opening.isNotEmpty) ...[
            _opening(c, first.opening),
            const SizedBox(height: 10),
          ],
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
            decoration: BoxDecoration(
              color: c.readingPaper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.rule),
            ),
            child: Text.rich(
              key: const Key('quran-continuous-text'),
              TextSpan(
                children: [
                  for (var i = 0; i < surah.verses.length; i++) ...[
                    TextSpan(
                      text: i == 0 ? first.firstVerse : surah.verses[i],
                      style: _activeAyah == i + 1
                          ? TextStyle(backgroundColor: c.badge, color: c.ink)
                          : null,
                    ),
                    const TextSpan(text: '\u00a0'),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: KeyedSubtree(
                        key: _anchors[i],
                        child: _verseMarker(c, i + 1),
                      ),
                    ),
                    if (i != surah.verses.length - 1) const TextSpan(text: ' '),
                  ],
                ],
              ),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.start,
              style: _textStyle(c).copyWith(height: 2.08),
            ),
          ),
        ],
      );

  Widget _verseMarker(QuranColors c, int number) => Semantics(
    label: 'نهاية آية ${_arabicNumber(number)}',
    excludeSemantics: true,
    child: Container(
      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: c.badge,
        border: Border.all(color: c.rule),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          _arabicNumber(number),
          style: TextStyle(
            fontFamily: 'Cairo',
            color: c.ink,
            fontSize: 12,
            height: 1.25,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
  );

  Widget _cards(
    QuranColors c,
    ({String opening, String firstVerse}) first,
    bool hasOpening,
  ) => SingleChildScrollView(
    key: const PageStorageKey('quran-ayah-cards'),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasOpening) ...[
          _opening(c, first.opening),
          const SizedBox(height: 7),
        ],
        for (var i = 0; i < surah.verses.length; i++) ...[
          Container(
            key: _anchors[i],
            decoration: BoxDecoration(
              color: _activeAyah == i + 1 ? c.badge : c.readingPaper,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.rule),
            ),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'آية ${_arabicNumber(i + 1)}',
                        style: TextStyle(color: c.secondary),
                      ),
                    ),
                    IconButton(
                      tooltip: 'احفظ الآية ${_arabicNumber(i + 1)}',
                      onPressed: () => _saveAyah(i + 1),
                      icon: Icon(
                        _markedAyah == i + 1
                            ? Icons.bookmark
                            : Icons.bookmark_border,
                        size: 19,
                      ),
                    ),
                  ],
                ),
                Text(
                  i == 0 ? first.firstVerse : surah.verses[i],
                  style: _textStyle(c),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
        ],
      ],
    ),
  );
}
