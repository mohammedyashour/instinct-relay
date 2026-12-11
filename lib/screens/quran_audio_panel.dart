import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../services/quran_audio.dart';
import '../services/quran_timings.dart';
import '../widgets/quran_design.dart';

class QuranAudioPanel extends StatefulWidget {
  const QuranAudioPanel({
    super.key,
    required this.surah,
    required this.surahName,
    required this.verseCount,
    required this.expanded,
    required this.onToggle,
    required this.onAyah,
    required this.onSaveAyah,
    this.initialAyah,
    this.loadOnline = QuranTimingSource.online,
  });
  final int surah;
  final String surahName;
  final int verseCount;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<int?> onAyah;
  final ValueChanged<int> onSaveAyah;
  final int? initialAyah;
  final Future<QuranTimedTrack?> Function(QuranReciter, int, int) loadOnline;

  @override
  State<QuranAudioPanel> createState() => QuranAudioPanelState();
}

class QuranAudioPanelState extends State<QuranAudioPanel> {
  final _store = QuranAudioStore();
  final _player = AudioPlayer();
  QuranReciter _reciter = QuranReciter.catalog.first;
  StreamSubscription<PlayerState>? _subscription;
  StreamSubscription<Duration>? _position;
  bool _durationVerified = false;
  bool _played = false;
  QuranTimedTrack? _track;
  int? _ayah;
  double _speed = 1;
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
      if (!mounted) return;
      setState(() => _state = state);
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        setState(() => _durationVerified = false);
        _updateAyah(null);
      }
    });
    _position = _player.onPositionChanged.listen((time) {
      if (mounted) _updateAyah(_durationVerified ? _track?.at(time) : null);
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

  void _updateAyah(int? ayah) {
    if (_ayah == ayah) return;
    setState(() => _ayah = ayah);
    widget.onAyah(ayah);
  }

  Future<void> _start({int? ayah}) async {
    final file = await _savedFile(_reciter);
    final track = file == null
        ? await widget.loadOnline(_reciter, widget.surah, widget.verseCount)
        : await QuranTimingSource.offline(
            file,
            _reciter,
            widget.surah,
            widget.verseCount,
          );
    if (!mounted) return;
    _updateAyah(null);
    setState(() {
      _track = track;
      _durationVerified = false;
    });
    await _player.setSource(
      file != null
          ? DeviceFileSource(file.path, mimeType: 'audio/mpeg')
          : UrlSource(
              (track?.uri ?? _reciter.audio(widget.surah)).toString(),
              mimeType: 'audio/mpeg',
            ),
    );
    if (!mounted) return;
    final duration = track != null ? await _player.getDuration() : null;
    if (!mounted) return;
    final verified =
        duration != null &&
        track != null &&
        (duration.inMilliseconds - track.durationMs).abs() <= 1000;
    setState(() => _durationVerified = verified);
    final position = ayah != null && verified ? track.startOf(ayah) : null;
    if (position != null) await _player.seek(position);
    if (!mounted) return;
    await _player.resume();
    if (!mounted) return;
    _played = true;
    if (_speed != 1) await _player.setPlaybackRate(_speed);
  }

  Future<void> _play() => _action(() async {
    if (_state == PlayerState.playing) return _player.pause();
    if (_state == PlayerState.paused) return _player.resume();
    await _start(ayah: !_played ? widget.initialAyah : null);
  }, 'تعذّر تشغيل التلاوة. تأكّد من الإنترنت أو نزّل السورة أولاً.');

  bool get canSeekAyah =>
      _track != null &&
      _durationVerified &&
      (_state == PlayerState.playing || _state == PlayerState.paused);

  Future<void> seekAyah(int ayah) async {
    final start = canSeekAyah ? _track?.startOf(ayah) : null;
    if (start == null) return;
    await _action(() => _player.seek(start), 'تعذّر الانتقال في التلاوة.');
  }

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
        final track = await widget.loadOnline(
          _reciter,
          widget.surah,
          widget.verseCount,
        );
        if (!mounted) return;
        final file = await _store.download(
          _reciter,
          widget.surah,
          client: client,
          audioUri: track?.uri,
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
        if (track != null) {
          try {
            await QuranTimingSource.bindDownloaded(file, track);
          } catch (_) {
            /* Audio still available. */
          }
        }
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
    unawaited(_position?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: _state == PlayerState.playing ? 'إيقاف مؤقت' : 'تشغيل',
              onPressed: _busy ? null : _play,
              icon: Icon(
                _state == PlayerState.playing
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_fill,
                size: 31,
                color: c.palette.emerald,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _reciter.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.ink, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    _ayah != null ? 'الآية $_ayah' : 'تلاوة السورة',
                    style: TextStyle(color: c.secondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (_ayah != null)
              IconButton(
                tooltip: 'احفظ الآية الحالية',
                onPressed: () => widget.onSaveAyah(_ayah!),
                icon: const Icon(Icons.bookmark_add_outlined),
              ),
            IconButton(
              tooltip: widget.expanded ? 'طي أدوات التلاوة' : 'خيارات التلاوة',
              onPressed: widget.onToggle,
              icon: Icon(widget.expanded ? Icons.expand_more : Icons.tune),
            ),
          ],
        ),
        if (widget.expanded) ...[
          DropdownButtonFormField<QuranReciter>(
            isExpanded: true,
            dropdownColor: c.paper,
            iconEnabledColor: c.gold,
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
                        final wasPlaying = _state == PlayerState.playing;
                        final previousAyah = _ayah;
                        await _player.stop();
                        if (!mounted) return;
                        _updateAyah(null);
                        setState(() {
                          _reciter = reciter;
                          _track = null;
                          _saved = false;
                        });
                        await _refreshSaved();
                        if (wasPlaying && mounted)
                          await _start(ayah: previousAyah);
                      }, 'تعذّر تغيير القارئ.'),
                    );
                  },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              PopupMenuButton<double>(
                enabled: !_busy,
                tooltip: 'سرعة التلاوة',
                initialValue: _speed,
                onSelected: (v) => _action(() async {
                  if (_state == PlayerState.playing ||
                      _state == PlayerState.paused)
                    await _player.setPlaybackRate(v);
                  if (mounted) setState(() => _speed = v);
                }, 'تعذّر ضبط سرعة التلاوة.'),
                itemBuilder: (_) => [
                  for (final v in [0.75, 1.0, 1.25, 1.5])
                    PopupMenuItem(
                      value: v,
                      child: Text('${v}×', textDirection: TextDirection.ltr),
                    ),
                ],
                child: Chip(
                  label: Text('${_speed}×', textDirection: TextDirection.ltr),
                  avatar: const Icon(Icons.speed, size: 18),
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
                  color: c.gold,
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
          if (!_durationVerified &&
              (_state == PlayerState.playing || _state == PlayerState.paused))
            Text(
              'توقيت الآيات غير متاح لهذه النسخة الصوتية',
              style: TextStyle(color: c.secondary, fontSize: 12),
            ),
        ],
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
