import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../services/quran_audio.dart';

class QuranAudioPanel extends StatefulWidget {
  const QuranAudioPanel({super.key, required this.surah});
  final int surah;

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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DropdownButtonFormField<QuranReciter>(
        isExpanded: true,
        initialValue: _reciter,
        decoration: const InputDecoration(labelText: 'القارئ'),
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
            onPressed: _busy ? null : _play,
            icon: Icon(
              _state == PlayerState.playing
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
            ),
            label: Text(_state == PlayerState.playing ? 'إيقاف مؤقت' : 'تشغيل'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : (_saved ? null : _save),
            icon: Icon(
              _saved ? Icons.offline_pin_outlined : Icons.download_rounded,
            ),
            label: Text(_saved ? 'محفوظة للأوفلاين' : 'تنزيل السورة'),
          ),
          if (_saved)
            IconButton(
              tooltip: 'حذف التنزيل',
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
        const Text('جاري تنزيل التلاوة. خلّي الصفحة مفتوحة.'),
      ],
      if (_error != null)
        Text(
          _error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
