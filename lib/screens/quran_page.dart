import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/quran_text.dart';
import '../theme/app_theme.dart';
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
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Column(
      children: [
        PageHeader(
          title: 'المصحف',
          subtitle: 'اقرأ القرآن بدون إنترنت',
          leading: RoundBackButton(onTap: widget.onBack),
          trailing: IconButton(
            onPressed: _credits,
            tooltip: 'مصادر المصحف',
            icon: const Icon(Icons.info_outline),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              labelText: 'ابحث باسم السورة أو رقمها',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<QuranSurah>>(
            future: _text,
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return const Center(child: Text('تعذّر فتح نص المصحف'));
              if (!snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              final surahs = findSurahs(snapshot.data!, _query).toList();
              if (surahs.isEmpty)
                return const Center(
                  child: Text('لم تُعثر على سورة بهذا الاسم'),
                );
              final p = context.palette;
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: surahs.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, i) {
                  final surah = surahs[i];
                  return Card(
                    color: p.surface,
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: p.mintSoft,
                        foregroundColor: p.emeraldDeep,
                        child: Text(_arabicNumber(surah.number)),
                      ),
                      title: Text(
                        surah.name,
                        style: const TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: 23,
                        ),
                      ),
                      subtitle: Text(
                        '${_arabicNumber(surah.verses.length)} آية',
                      ),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => _SurahReader(surah: surah),
                          ),
                        );
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );
}

String _arabicNumber(int number) => number
    .toString()
    .split('')
    .map((char) => '٠١٢٣٤٥٦٧٨٩'[int.parse(char)])
    .join();

class _SurahReader extends StatelessWidget {
  const _SurahReader({required this.surah});

  final QuranSurah surah;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final first = surah.openingDisplay;
    final hasOpening = first.opening.isNotEmpty;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            surah.name,
            style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 28),
          ),
          actions: [
            IconButton(
              tooltip: 'استمع للتلاوة',
              icon: const Icon(Icons.headphones_rounded),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (context) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      child: QuranAudioPanel(surah: surah.number),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        backgroundColor: p.canvas,
        body: SafeArea(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            itemCount: surah.verses.length + (hasOpening ? 1 : 0),
            separatorBuilder: (_, _) => Divider(color: p.line, height: 1),
            itemBuilder: (context, i) {
              final style = TextStyle(
                fontFamily: 'AmiriQuran',
                fontSize: 30,
                height: 1.95,
                color: p.ink,
              );
              if (hasOpening && i == 0) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    first.opening,
                    key: const Key('quran-opening'),
                    textAlign: TextAlign.center,
                    style: style,
                  ),
                );
              }
              final index = i - (hasOpening ? 1 : 0);
              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 4,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'آية ${_arabicNumber(index + 1)}',
                      style: TextStyle(color: p.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      index == 0 ? first.firstVerse : surah.verses[index],
                      textAlign: TextAlign.start,
                      style: style,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
