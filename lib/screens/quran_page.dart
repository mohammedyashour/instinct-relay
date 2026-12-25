import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/quran_text.dart';
import '../services/quran_audio.dart';
import '../services/quran_juz.dart';
import '../services/quran_bookmark.dart';
import '../widgets/quran_design.dart';
import '../widgets/quran_reader_chrome.dart';
import 'quran_audio_panel.dart';
import 'quran_wird_page.dart';
import '../services/quran_wird.dart';

class QuranPage extends StatefulWidget {
  const QuranPage({super.key, required this.onBack, this.openWird = false});
  final bool openWird;

  final VoidCallback onBack;

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  late final Future<List<QuranSurah>> _text = loadQuranText();
  late final Future<List<QuranJuz>> _juz = _text.then(loadQuranJuz);
  final _search = TextEditingController();
  String _query = '';
  bool _showJuz = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _switchIndex(bool juz) {
    if (juz == _showJuz) return;
    FocusScope.of(context).unfocus();
    _search.clear();
    setState(() {
      _query = '';
      _showJuz = juz;
    });
  }

  bool _continuous = true;
  QuranResume? _resume;
  Set<int> _favorites = {};

  @override
  void initState() {
    super.initState();
    _loadBookmark();
    if (widget.openWird)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openWird();
      });
  }

  Future<void> _loadBookmark() async {
    try {
      final resume = await QuranResume.read();
      final favorites = await QuranFavorites.read();
      if (mounted)
        setState(() {
          _resume = resume;
          _favorites = favorites;
        });
    } catch (_) {
      /* Reading remains available without bookmarks. */
    }
  }

  Future<void> _openSurah(
    QuranSurah surah, {
    int? ayah,
    String? reciter,
  }) async {
    FocusScope.of(context).unfocus();
    if (reciter == null) {
      unawaited(
        QuranResume(surah.number, ayah ?? 1).save().catchError((Object _) {}),
      );
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SurahReader(
          surah: surah,
          continuous: _continuous,
          initialAyah: ayah,
          initialReciter: reciter,
          favorite: _favorites.contains(surah.number),
          onModeChanged: (value) => _continuous = value,
        ),
      ),
    );
    if (mounted) await _loadBookmark();
  }

  Future<void> _openWird() async {
    final proceed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            QuranWirdPage(onContinue: () => Navigator.pop(context, true)),
      ),
    );
    if (!mounted || proceed != true) return;
    final latest = _resume;
    if (latest == null) return;
    final text = await _text;
    if (mounted &&
        latest.surah <= text.length &&
        latest.ayah <= text[latest.surah - 1].verses.length) {
      await _openSurah(
        text[latest.surah - 1],
        ayah: latest.ayah,
        reciter: latest.reciter,
      );
    }
  }

  Future<void> _credits() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('مصادر المصحف'),
      content: const SelectionArea(
        child: Text(
          'نص القرآن بالرسم العثماني، إصدار 1.1، من مشروع تنزيل (Tanzil Project). '
          'النص محفوظ كما نشره المصدر دون تعديل.\nhttps://tanzil.net/\n\n'
          'حدود الأجزاء وترقيم صفحات مصحف المدينة: تنزيل (رخصة CC BY).\nhttps://tanzil.net/docs/quran_metadata\n\n'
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
                if (_resume case final saved?
                    when snapshot.hasData &&
                        saved.surah <= snapshot.data!.length &&
                        saved.ayah <=
                            snapshot.data![saved.surah - 1].verses.length)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    sliver: SliverToBoxAdapter(
                      child: Material(
                        color: c.paper,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(17),
                          side: BorderSide(color: c.rule),
                        ),
                        child: ListTile(
                          key: const Key('quran-continue'),
                          leading: CircleAvatar(
                            backgroundColor: c.badge,
                            foregroundColor: c.ink,
                            child: Icon(
                              saved.reciter == null
                                  ? Icons.auto_stories_outlined
                                  : Icons.headphones_rounded,
                            ),
                          ),
                          title: Text(
                            'كمّل من آخر مكان',
                            style: TextStyle(
                              color: c.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            '${saved.reciter == null ? 'قراءة' : 'استماع'} · ${snapshot.data![saved.surah - 1].name} · آية ${_arabicNumber(saved.ayah)}',
                            style: TextStyle(color: c.secondary),
                          ),
                          trailing: Icon(
                            Icons.chevron_left_rounded,
                            color: c.secondary,
                          ),
                          onTap: () => _openSurah(
                            snapshot.data![saved.surah - 1],
                            ayah: saved.ayah,
                            reciter: saved.reciter,
                          ),
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: Card(
                      child: ListTile(
                        key: const Key('quran-wird'),
                        leading: const Icon(Icons.calendar_today_outlined),
                        title: const Text('الورد اليومي'),
                        subtitle: const Text('هدف القراءة والتذكير'),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: _openWird,
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        for (final option in [
                          (false, 'السور'),
                          (true, 'الأجزاء'),
                        ]) ...[
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                textStyle: const TextStyle(
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w800,
                                ),
                                minimumSize: const Size(48, 48),
                                foregroundColor: _showJuz == option.$1
                                    ? Colors.white
                                    : c.ink,
                                backgroundColor: _showJuz == option.$1
                                    ? quranEmerald
                                    : c.paper,
                                side: BorderSide(
                                  color: _showJuz == option.$1
                                      ? quranEmerald
                                      : c.rule,
                                ),
                              ),
                              onPressed: () => _switchIndex(option.$1),
                              child: Text(option.$2),
                            ),
                          ),
                          if (!option.$1) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: TextField(
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      style: TextStyle(color: c.ink),
                      decoration: InputDecoration(
                        fillColor: c.paper,
                        filled: true,
                        labelText: _showJuz
                            ? 'ابحث باسم الجزء أو رقمه'
                            : 'ابحث باسم السورة أو رقمها',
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
                if (_showJuz)
                  _juzSliver(snapshot.data ?? [], c)
                else ...[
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
                              style: TextStyle(
                                color: c.secondary,
                                fontSize: 12,
                              ),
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
                                _favorites.contains(surah.number)
                                    ? Icons.star_rounded
                                    : Icons.chevron_left_rounded,
                                color: c.secondary,
                              ),
                              onTap: () => _openSurah(surah),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _juzSliver(List<QuranSurah> surahs, QuranColors c) =>
      FutureBuilder<List<QuranJuz>>(
        future: _juz,
        builder: (context, snapshot) {
          if (!snapshot.hasData || surahs.isEmpty)
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: snapshot.hasError
                      ? const Text('تعذّر فتح فهرس الأجزاء')
                      : const CircularProgressIndicator(),
                ),
              ),
            );
          final query = _query.trim();
          final numeric = int.tryParse(
            query.runes
                .map(
                  (n) => n >= 0x660 && n <= 0x669
                      ? '${n - 0x660}'
                      : n >= 0x6f0 && n <= 0x6f9
                      ? '${n - 0x6f0}'
                      : String.fromCharCode(n),
                )
                .join(),
          );
          final list = snapshot.data!
              .where(
                (j) =>
                    query.isEmpty ||
                    (numeric != null
                        ? j.number == numeric
                        : normalizeQuranSearch(j.commonName ?? '')
                              .contains(normalizeQuranSearch(query))),
              )
              .toList();
          if (list.isEmpty)
            return const SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('لم يُعثر على جزء بهذا الاسم أو الرقم'),
                ),
              ),
            );
          return SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 7),
              itemBuilder: (_, i) {
                final juz = list[i];
                final starting = surahs[juz.surah - 1];
                final next = juz.number == 30
                    ? null
                    : snapshot.data![juz.number];
                return _JuzTile(
                  juz: juz,
                  starting: starting,
                  onOpen: () => _openJuz(juz, next, surahs),
                );
              },
            ),
          );
        },
      );

  Future<void> _openJuz(
    QuranJuz juz,
    QuranJuz? next,
    List<QuranSurah> surahs,
  ) async {
    FocusScope.of(context).unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _JuzContents(
          juz: juz,
          next: next,
          surahs: surahs,
          onOpen: (surah, ayah) => _openSurah(surah, ayah: ayah),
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

class _JuzTile extends StatelessWidget {
  const _JuzTile({
    required this.juz,
    required this.starting,
    required this.onOpen,
  });
  final QuranJuz juz;
  final QuranSurah starting;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return Material(
      color: c.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: c.rule),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: c.badge,
          foregroundColor: c.ink,
          child: Text(_arabicNumber(juz.number)),
        ),
        title: Text(
          juz.commonName == null
              ? 'الجزء ${_arabicNumber(juz.number)}'
              : 'جزء ${juz.commonName}',
          style: TextStyle(color: c.ink, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          '${starting.name} · الآية ${_arabicNumber(juz.ayah)} · ص ${_arabicNumber(juz.page)}',
          style: TextStyle(color: c.secondary),
        ),
        trailing: Icon(Icons.chevron_left_rounded, color: c.secondary),
        onTap: onOpen,
      ),
    );
  }
}

class _JuzContents extends StatelessWidget {
  const _JuzContents({
    required this.juz,
    required this.next,
    required this.surahs,
    required this.onOpen,
  });
  final QuranJuz juz;
  final QuranJuz? next;
  final List<QuranSurah> surahs;
  final void Function(QuranSurah, int) onOpen;
  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    final endSurah = next == null
        ? surahs.length
        : next!.surah - (next!.ayah == 1 ? 1 : 0);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.canvas,
        appBar: AppBar(
          title: Text(
            juz.commonName == null
                ? 'الجزء ${_arabicNumber(juz.number)}'
                : 'جزء ${juz.commonName}',
          ),
          backgroundColor: quranEmerald,
          foregroundColor: Colors.white,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'سور وآيات هذا الجزء',
              style: TextStyle(
                color: c.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 9),
            for (var num = juz.surah; num <= endSurah; num++)
              Builder(
                builder: (context) {
                  final surah = surahs[num - 1];
                  final from = num == juz.surah ? juz.ayah : 1;
                  final to = num == next?.surah
                      ? next!.ayah - 1
                      : surah.verses.length;
                  return Card(
                    child: ListTile(
                      title: Text(
                        surah.name,
                        style: const TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: 24,
                        ),
                      ),
                      subtitle: Text(
                        'الآيات ${_arabicNumber(from)} إلى ${_arabicNumber(to)}',
                      ),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => onOpen(surah, from),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SurahReader extends StatefulWidget {
  const _SurahReader({
    required this.surah,
    required this.continuous,
    required this.onModeChanged,
    this.initialAyah,
    this.initialReciter,
    required this.favorite,
  });
  final QuranSurah surah;
  final bool continuous;
  final ValueChanged<bool> onModeChanged;
  final int? initialAyah;
  final String? initialReciter;
  final bool favorite;

  @override
  State<_SurahReader> createState() => _SurahReaderState();
}

class _SurahReaderState extends State<_SurahReader> {
  late bool _continuous = widget.continuous;

  QuranSurah get surah => widget.surah;
  late final _anchors = List.generate(surah.verses.length, (_) => GlobalKey());
  bool _audioExpanded = false;
  late bool _favorite = widget.favorite;
  bool _favoriteWorking = false;
  Future<void> _toggleFavorite() async {
    if (_favoriteWorking) return;
    _favoriteWorking = true;
    try {
      await QuranFavorites.set(surah.number, !_favorite);
      if (mounted) setState(() => _favorite = !_favorite);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تعذّر تعديل المفضلة')));
    } finally {
      _favoriteWorking = false;
    }
  }

  final _audioKey = GlobalKey<QuranAudioPanelState>();
  int? _activeAyah;
  int? _markedAyah;
  int? _viewAyah;
  bool _userScroll = false;
  final _viewport = GlobalKey();

  void _remember(int ayah, {String? reciter}) {
    unawaited(
      QuranResume(
        surah.number,
        ayah,
        reciter: reciter,
      ).save().catchError((Object _) {}),
    );
  }

  bool _readingScroll(ScrollNotification notice) {
    if (notice.depth != 0 || notice.metrics.axis != Axis.vertical) return false;
    if (notice is ScrollStartNotification)
      _userScroll = notice.dragDetails != null;
    if (notice is ScrollUpdateNotification && notice.dragDetails != null)
      _userScroll = true;
    if (notice is ScrollEndNotification && _userScroll) {
      _userScroll = false;
      final viewport = _viewport.currentContext?.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize) return false;
      final top = viewport.localToGlobal(Offset.zero).dy;
      final bottom = top + viewport.size.height;
      for (var i = 0; i < _anchors.length; i++) {
        final marker = _anchors[i].currentContext?.findRenderObject();
        if (marker is! RenderBox || !marker.hasSize) continue;
        final y = marker.localToGlobal(Offset.zero).dy;
        if (y + marker.size.height > top && y < bottom) {
          _viewAyah = i + 1;
          _remember(i + 1);
          break;
        }
      }
    }
    return false;
  }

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
    // Continuous text markers are at the end of each ayah. Anchor to
    // the preceding marker so the requested ayah begins in view, even
    // when it is too long for one screen. Cards anchor at their own top.
    final index = _continuous && verse > 1 ? verse - 2 : verse - 1;
    final target = _anchors[index].currentContext;
    if (target != null) Scrollable.ensureVisible(target, alignment: .08);
  }

  Future<void> _saveAyah(int ayah) async {
    try {
      await QuranBookmark(surah.number, ayah).save();
      await QuranResume(surah.number, ayah).save();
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

  Future<void> _markWird() async {
    try {
      final goal = await QuranWird.read();
      if (!mounted) return;
      final ayah = _viewAyah ?? widget.initialAyah ?? 1;
      if (goal.target == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('حدّد هدفك من صفحة الورد اليومي أولًا.'),
          ),
        );
        return;
      }
      final page = goal.pages
          ? await QuranWird.pageOf(surah.number, ayah)
          : null;
      if (!mounted) return;
      var from = ayah, through = ayah;
      final selection = await showDialog<(int, int)>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialog) => AlertDialog(
            title: const Text('سجّل قراءتك'),
            content: page != null
                ? Text('صفحة ${_arabicNumber(page)} من مصحف المدينة')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(surah.name),
                      DropdownButton<int>(
                        isExpanded: true,
                        value: from,
                        items: [
                          for (var n = 1; n <= surah.verses.length; n++)
                            DropdownMenuItem(
                              value: n,
                              child: Text('من آية ${_arabicNumber(n)}'),
                            ),
                        ],
                        onChanged: (n) {
                          if (n != null)
                            setDialog(() {
                              from = n;
                              if (through < from) through = from;
                            });
                        },
                      ),
                      DropdownButton<int>(
                        isExpanded: true,
                        value: through,
                        items: [
                          for (var n = from; n <= surah.verses.length; n++)
                            DropdownMenuItem(
                              value: n,
                              child: Text('إلى آية ${_arabicNumber(n)}'),
                            ),
                        ],
                        onChanged: (n) {
                          if (n != null) setDialog(() => through = n);
                        },
                      ),
                    ],
                  ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, (from, through)),
                child: const Text('قرأتها'),
              ),
            ],
          ),
        ),
      );
      if (selection == null || !mounted) return;
      final added = await QuranWird.mark(
        surah.number,
        selection.$1,
        selection.$2,
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(added ? 'انضافت لورد اليوم' : 'مسجّلة لليوم من قبل'),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذّر تسجيل القراءة.')));
    }
  }

  Future<void> _pickAyah({required bool save}) async {
    final value = await showDialog<int>(
      context: context,
      builder: (dialog) {
        int verse = _activeAyah ?? _viewAyah ?? _markedAyah ?? 1;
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
      _viewAyah = value;
      _jump(value);
      _remember(value);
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
        appBar: QuranReaderHeader(
          height: math.max(
            68.0,
            MediaQuery.textScalerOf(context).scale(27) * 1.5 + 6,
          ),
          title: surah.name,
          favorite: _favorite,
          onBack: () => Navigator.of(context).pop(),
          onIndex: () => Navigator.of(context).pop(),
          onFavorite: _toggleFavorite,
        ),
        backgroundColor: c.palette.isDark ? c.canvas : const Color(0xffe8f8f3),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 9, 14, 0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final mode = QuranReaderMode(
                      continuous: _continuous,
                      onChanged: (mode) {
                        setState(() => _continuous = mode);
                        widget.onModeChanged(mode);
                      },
                    );
                    final actions = [
                      IconButton(
                        tooltip: 'سجّل القراءة للورد',
                        icon: const Icon(Icons.check_circle_outline),
                        onPressed: _markWird,
                      ),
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
                    ];
                    final large =
                        MediaQuery.textScalerOf(context).scale(14) > 20;
                    if (large && constraints.maxWidth < 520) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          mode,
                          Wrap(children: actions),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: mode),
                        ...actions,
                      ],
                    );
                  },
                ),
              ),
              Expanded(
                child: SizedBox.expand(
                  key: _viewport,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _readingScroll,
                    child: _continuous
                        ? _flow(c, first)
                        : _cards(c, first, hasOpening),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) => ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .42,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 3, 12, 4),
                    child: QuranAudioPanel(
                      key: _audioKey,
                      surah: surah.number,
                      surahName: surah.name,
                      verseCount: surah.verses.length,
                      initialAyah: widget.initialAyah,
                      initialReciter: QuranReciter.catalog
                          .where((r) => r.slug == widget.initialReciter)
                          .firstOrNull,
                      onListeningAyah: (ayah, reciter) =>
                          _remember(ayah, reciter: reciter.slug),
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

  Widget _flow(
    QuranColors c,
    ({String opening, String firstVerse}) first,
  ) => ListView(
    key: const PageStorageKey('quran-flow'),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
    children: [
      QuranPaperFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (first.opening.isNotEmpty) ...[
              _opening(c, first.opening),
              const SizedBox(height: 10),
            ],
            Text.rich(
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
          ],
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
        color: c.palette.isDark ? c.badge : const Color(0xffdef0e7),
        border: Border.all(
          color: c.palette.isDark ? c.rule : const Color(0xffcbe7da),
        ),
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
    child: QuranPaperFrame(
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
                color: _activeAyah == i + 1 ? c.badge : c.paper,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.rule),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _verseMarker(c, i + 1),
                      const SizedBox(width: 8),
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
    ),
  );
}
