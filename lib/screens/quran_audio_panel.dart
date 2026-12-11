import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../services/quran_audio.dart';
import '../widgets/quran_design.dart';

class QuranAudioPanel extends StatefulWidget {
  const QuranAudioPanel({
    super.key,
    required this.surah,
    required this.surahName,
  });
  final int surah;
  final String surahName;

  @override
  State<QuranAudioPanel> createState() => _QuranAudioPanelState();
}

class _QuranAudioPanelState extends State<QuranAudioPanel> {
  final _store = QuranAudioStore();
  final _player = AudioPlayer();
  QuranReciter _reciter = QuranReciter.catalog.first;
  StreamSubscription<PlayerState>? _subscription;
  HttpClient? _download;
  PlayerState _state = PlayerState.stopped;
  bool _saved = false;
  bool _busy = false;
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _subscription = _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _state = state);
    });
    unawaited(_refreshSaved());
  }

  Future<File?> _savedFile(QuranReciter reciter) async {
    try {
      return await _store.saved(reciter, widget.surah);
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshSaved() async {
    final reciter = _reciter;
    final file = await _savedFile(reciter);
    if (mounted && reciter == _reciter) setState(() => _saved = file != null);
  }

  Future<void> _action(Future<void> Function() run, String error) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await run();
    } catch (_) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _play() => _action(() async {
    if (_state == PlayerState.playing) return _player.pause();
    if (_state == PlayerState.paused) return _player.resume();
    final file = await _savedFile(_reciter);
    if (!mounted) return;
    await _player.play(
      file != null
          ? DeviceFileSource(file.path, mimeType: 'audio/mpeg')
          : UrlSource(
              _reciter.audio(widget.surah).toString(),
              mimeType: 'audio/mpeg',
            ),
    );
  }, 'تعذّر تشغيل التلاوة. تأكّد من الإنترنت أو نزّل السورة أولاً.');

  Future<void> _save() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('تنزيل التلاوة'),
        content: const Text(
          'بتنحفظ السورة داخل التطبيق للسماع بدون إنترنت. السور الطويلة ممكن تستهلك بيانات ومساحة كبيرة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('تنزيل'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    await _action(() async {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      setState(() {
        _download = client;
        _progress = null;
      });
      try {
        await _store.download(
          _reciter,
          widget.surah,
          client: client,
          progress: (value) {
            if (mounted &&
                (_progress == null ||
                    value == null ||
                    value - _progress! >= .01 ||
                    value == 1)) {
              setState(() => _progress = value);
            }
          },
        );
        if (mounted) setState(() => _saved = true);
      } finally {
        client.close(force: true);
        if (mounted) setState(() => _download = null);
      }
    }, 'ما اكتمل التنزيل. تأكّد من الإنترنت والمساحة وجرّب مرة ثانية.');
  }

  @override
  void dispose() {
    _download?.close(force: true);
    unawaited(_subscription?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context, deepSurface: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          decoration: BoxDecoration(
            color: QuranColors.deep,
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.headphones_rounded,
                color: QuranColors.gold,
                size: 27,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'التلاوة',
                      style: TextStyle(
                        color: QuranColors.gold,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      widget.surahName,
                      style: const TextStyle(
                        fontFamily: 'AmiriQuran',
                        color: QuranColors.cream,
                        fontSize: 23,
                      ),
                    ),
                  ],
                ),
              ),
              const QuranOrnament(size: 33),
            ],
          ),
        ),
        const SizedBox(height: 13),
        DropdownButtonFormField<QuranReciter>(
          isExpanded: true,
          dropdownColor: c.paper,
          iconEnabledColor: QuranColors.gold,
          style: TextStyle(color: c.ink, fontFamily: 'Cairo', fontSize: 15),
          initialValue: _reciter,
          decoration: InputDecoration(
            labelText: 'القارئ',
            labelStyle: TextStyle(color: c.secondary),
            floatingLabelStyle: TextStyle(color: c.secondary),
            filled: true,
            fillColor: c.paper,
          ),
          items: [
            for (final reciter in QuranReciter.catalog)
              DropdownMenuItem(
                value: reciter,
                child: Text(reciter.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _busy
              ? null
              : (reciter) {
                  if (reciter == null || reciter == _reciter) return;
                  unawaited(
                    _action(() async {
                      await _player.stop();
                      if (!mounted) return;
                      setState(() {
                        _reciter = reciter;
                        _saved = false;
                      });
                      await _refreshSaved();
                    }, 'تعذّر تغيير القارئ.'),
                  );
                },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: QuranColors.gold,
                foregroundColor: QuranColors.deep,
                textStyle: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: _busy ? null : _play,
              icon: Icon(
                _state == PlayerState.playing
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
              label: Text(
                _state == PlayerState.playing ? 'إيقاف مؤقت' : 'تشغيل',
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: c.ink,
                side: BorderSide(color: c.rule),
                textStyle: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: _busy ? null : (_saved ? null : _save),
              icon: Icon(
                _saved ? Icons.offline_pin_outlined : Icons.download_rounded,
              ),
              label: Text(_saved ? 'محفوظة للأوفلاين' : 'تنزيل السورة'),
            ),
            if (_saved)
              IconButton(
                tooltip: 'حذف التنزيل',
                color: QuranColors.gold,
                icon: const Icon(Icons.delete_outline),
                onPressed: _busy
                    ? null
                    : () => _action(() async {
                        await _player.stop();
                        await _store.remove(_reciter, widget.surah);
                        await _refreshSaved();
                      }, 'تعذّر حذف التنزيل.'),
              ),
          ],
        ),
        if (_download != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _progress),
          Text(
            'جاري تنزيل التلاوة. خلّي الصفحة مفتوحة.',
            style: TextStyle(color: c.ink),
          ),
        ],
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Color(0xffffb4aa))),
      ],
    );
  }
}
