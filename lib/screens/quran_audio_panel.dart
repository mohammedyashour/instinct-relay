import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../services/quran_audio.dart';
import '../services/quran_media_controls.dart';
import '../services/quran_timings.dart';
import '../services/relay_api.dart';
import '../services/safe_call.dart';
import '../widgets/quran_design.dart';
import '../widgets/quran_reader_chrome.dart';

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
    this.initialReciter,
    this.onListeningAyah,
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
  final QuranReciter? initialReciter;
  final void Function(int ayah, QuranReciter reciter)? onListeningAyah;
  final Future<QuranTimedTrack?> Function(QuranReciter, int, int) loadOnline;

  @override
  State<QuranAudioPanel> createState() => QuranAudioPanelState();
}

class QuranAudioPanelState extends State<QuranAudioPanel>
    with WidgetsBindingObserver {
  final _store = QuranAudioStore();
  final _player = AudioPlayer();
  final _media = QuranMediaControls();
  Future<void> _transport = Future<void>.value();
  late QuranReciter _reciter =
      widget.initialReciter ?? QuranReciter.catalog.first;
  int? _reportedAyah;
  Duration _exactPosition = Duration.zero;
  StreamSubscription<PlayerState>? _subscription;
  StreamSubscription<Duration>? _position;
  StreamSubscription<Duration>? _durationEvents;
  Duration _elapsed = Duration.zero;
  Duration? _total;
  bool _durationVerified = false;
  bool _startedAtBeginning = false;
  bool _played = false;
  QuranTimedTrack? _track;
  int? _ayah;
  double _speed = 1;
  HttpClient? _download;
  PlayerState _state = PlayerState.stopped;
  bool _saved = false;
  bool _fileChecked = false;
  bool? _sourceLocal;
  String _network = 'unknown';
  int? _expectedBytes;
  bool _busy = false;
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _media.bind(_mediaCommand);
    // Frame callbacks stop when Android hides the Flutter UI. A timer keeps
    // media position and verified ayah state in sync while the screen is off.
    _player.positionUpdater = TimerPositionUpdater(
      getPosition: _player.getCurrentPosition,
      interval: const Duration(milliseconds: 200),
    );
    _subscription = _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _state = state);
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        setState(() {
          _durationVerified = false;
          if (state == PlayerState.stopped) {
            _elapsed = Duration.zero;
            _exactPosition = Duration.zero;
            _total = null;
          }
        });
        _reportedAyah = null;
        _updateAyah(null);
        unawaited(_media.clear());
      } else {
        if (state == PlayerState.playing) _recordListening();
        _syncMedia();
      }
    });
    _position = _player.onPositionChanged.listen((time) {
      if (!mounted) return;
      _exactPosition = time;
      if (_elapsed.inSeconds != time.inSeconds) {
        setState(() => _elapsed = time);
        _syncMedia();
      }
      _updateAyah(_durationVerified ? _track?.at(time) : null);
      _recordListening();
    });
    _durationEvents = _player.onDurationChanged.listen((d) {
      if (mounted && d > Duration.zero) {
        setState(() => _total = d);
        _syncMedia();
      }
    });
    unawaited(_refreshSaved());
    unawaited(_refreshNetwork());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshSaved());
      unawaited(_refreshNetwork());
    }
  }

  Future<String> _refreshNetwork() async {
    final state = await safeCall(RelayApi.quranAudioNetwork, 'unknown');
    if (mounted && _network != state) setState(() => _network = state);
    return state;
  }

  void _syncMedia() {
    if (_state != PlayerState.playing && _state != PlayerState.paused) return;
    unawaited(
      _media.update(
        title: 'سورة ${widget.surahName}',
        reciter: _reciter.name,
        playing: _state == PlayerState.playing,
        at: _exactPosition,
        duration: _total,
        speed: _speed,
      ),
    );
  }

  // Serialize native and inline transport commands. Downloading doesn't block
  // pause or resume from the notification, and never starts a second player.
  Future<void> _enqueue(Future<void> Function() run) {
    final next = _transport.then((_) async {
      if (mounted) await run();
    });
    _transport = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> _mediaCommand(String command, Duration? target) async {
    try {
      await _enqueue(() async {
        if (_state != PlayerState.playing && _state != PlayerState.paused)
          return;
        switch (command) {
          case 'play':
            if (_state == PlayerState.paused) await _player.resume();
          case 'pause':
            if (_state == PlayerState.playing) {
              await _capturePausePosition();
              if (mounted) await _player.pause();
            }
          case 'stop':
            await _player.stop();
          case 'seek':
            final total = _total;
            if (target == null || total == null || total <= Duration.zero)
              return;
            final at = Duration(
              milliseconds: target.inMilliseconds.clamp(
                0,
                total.inMilliseconds,
              ),
            );
            await _player.seek(at);
            if (!mounted) return;
            _exactPosition = at;
            setState(() => _elapsed = at);
            _updateAyah(_durationVerified ? _track?.at(at) : null);
            _syncMedia();
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر التحكم بالتلاوة.');
    }
  }

  Future<void> _capturePausePosition() async {
    try {
      final position = await _player.getCurrentPosition().timeout(
        const Duration(milliseconds: 350),
      );
      if (!mounted || position == null) return;
      _exactPosition = position;
      setState(() => _elapsed = position);
      _updateAyah(_durationVerified ? _track?.at(position) : null);
      _recordListening();
    } catch (_) {
      // Keep the last confirmed sample; never block pause over a read error.
    }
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
    if (mounted && reciter == _reciter) {
      setState(() {
        _saved = file != null;
        _fileChecked = true;
      });
    }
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

  void _recordListening() {
    final ayah = _ayah;
    if (_state != PlayerState.playing ||
        !_durationVerified ||
        ayah == null ||
        ayah == _reportedAyah)
      return;
    _reportedAyah = ayah;
    widget.onListeningAyah?.call(ayah, _reciter);
  }

  Future<void> _start({int? ayah}) async {
    final file = await _savedFile(_reciter);
    if (!mounted) return;
    final expectedLocal = _saved;
    setState(() {
      _saved = file != null;
      _fileChecked = true;
    });
    if (file == null && expectedLocal) {
      setState(
        () => _error = 'ملف التنزيل مش موجود. نزّل من جديد أو اضغط تشغيل للبث.',
      );
      return;
    }
    if (file == null && await _refreshNetwork() == 'offline') {
      if (mounted) {
        setState(
          () => _error =
              'ما في اتصال. البث يحتاج إنترنت؛ التلاوة المنزّلة تشتغل بدونه.',
        );
      }
      return;
    }
    if (!mounted) return;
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
    Duration? duration;
    try {
      duration = await _player.getDuration();
    } catch (_) {
      /* Unknown duration remains unlabelled. */
    }
    if (!mounted) return;
    final verified =
        duration != null &&
        track != null &&
        (duration.inMilliseconds - track.durationMs).abs() <= 1000;
    setState(() {
      _durationVerified = verified;
      _startedAtBeginning = ayah != null && ayah > 1 && !verified;
      _total = duration;
      _elapsed = Duration.zero;
      _exactPosition = Duration.zero;
    });
    final position = ayah != null && verified ? track.startOf(ayah) : null;
    if (position != null) {
      await _player.seek(position);
      if (!mounted) return;
      _exactPosition = position;
      setState(() => _elapsed = position);
    }
    if (!mounted) return;
    await _player.resume();
    if (!mounted) return;
    setState(() => _sourceLocal = file != null);
    _played = true;
    if (_speed != 1) await _player.setPlaybackRate(_speed);
  }

  Future<void> _play() => _action(
    () => _enqueue(() async {
      if (_state == PlayerState.playing) {
        await _capturePausePosition();
        if (mounted) await _player.pause();
        return;
      }
      if (_state == PlayerState.paused) return _player.resume();
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            stayAwake: true,
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );
      if (mounted) await _start(ayah: !_played ? widget.initialAyah : null);
    }),
    'تعذّر تشغيل التلاوة. تأكّد من الإنترنت أو نزّل السورة أولاً.',
  );

  bool get canSeekAyah =>
      _track != null &&
      _durationVerified &&
      (_state == PlayerState.playing || _state == PlayerState.paused);

  Future<void> seekAyah(int ayah) async {
    final start = canSeekAyah ? _track?.startOf(ayah) : null;
    if (start == null) return;
    await _action(
      () => _enqueue(() => _player.seek(start)),
      'تعذّر الانتقال في التلاوة.',
    );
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
      final network = await _refreshNetwork();
      if (!mounted) return;
      if (network == 'offline') {
        setState(() => _error = 'اتصل بالإنترنت لتنزّل تلاوة السورة.');
        return;
      }
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      setState(() {
        _download = client;
        _progress = null;
        _expectedBytes = null;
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
          availableBytes: () =>
              safeCall<int?>(RelayApi.quranAudioFreeBytes, null),
          expectedBytes: (size) {
            if (mounted) setState(() => _expectedBytes = size);
          },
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
      } on QuranAudioStorageFull {
        if (mounted)
          setState(() => _error = 'المساحة المتاحة ما بتكفي لتنزيل التلاوة.');
      } finally {
        client.close(force: true);
        if (mounted) setState(() => _download = null);
      }
    }, 'ما اكتمل التنزيل. تأكّد من الإنترنت والمساحة وجرّب مرة ثانية.');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _download?.close(force: true);
    unawaited(_media.clear());
    _media.unbind();
    unawaited(_subscription?.cancel());
    unawaited(_position?.cancel());
    unawaited(_durationEvents?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = QuranColors(context);
    final active =
        _state == PlayerState.playing || _state == PlayerState.paused;
    final local = active && _sourceLocal != null
        ? _sourceLocal
        : _fileChecked
        ? _saved
        : null;
    final sourceLabel = switch (local) {
      true => 'تلاوة محفوظة · بدون إنترنت',
      false when _network == 'offline' && !active =>
        'غير منزّلة · البث يحتاج إنترنت',
      false => 'بث عبر الإنترنت',
      null => 'جاري فحص التنزيل…',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuranPlaybackCard(
          reciter: _reciter.name,
          ayah: _ayah,
          playing: _state == PlayerState.playing,
          busy: _busy,
          elapsed: _elapsed,
          total: _total,
          expanded: widget.expanded,
          onToggle: widget.onToggle,
          onPlay: _play,
          onBookmark: _ayah != null ? () => widget.onSaveAyah(_ayah!) : null,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsetsDirectional.only(start: 6, top: 5),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: c.badge,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.rule),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    local == true
                        ? Icons.offline_pin_outlined
                        : _network == 'offline'
                        ? Icons.cloud_off_outlined
                        : Icons.cloud_outlined,
                    size: 15,
                    color: c.secondary,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    sourceLabel,
                    style: TextStyle(color: c.ink, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_startedAtBeginning &&
            (_state == PlayerState.playing || _state == PlayerState.paused))
          Text(
            'بدأ الصوت من أول السورة لأن توقيت الآيات غير متاح.',
            style: TextStyle(color: c.secondary, fontSize: 12),
          ),
        if (widget.expanded) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: DropdownButtonFormField<QuranReciter>(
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
                        _action(
                          () => _enqueue(() async {
                            final wasPlaying = _state == PlayerState.playing;
                            final previousAyah = _ayah;
                            await _player.stop();
                            if (!mounted) return;
                            _updateAyah(null);
                            setState(() {
                              _reciter = reciter;
                              _track = null;
                              _saved = false;
                              _fileChecked = false;
                              _sourceLocal = null;
                            });
                            await _refreshSaved();
                            if (wasPlaying && mounted)
                              await _start(ayah: previousAyah);
                          }),
                          'تعذّر تغيير القارئ.',
                        ),
                      );
                    },
            ),
          ),
          if (!_durationVerified &&
              (_state == PlayerState.playing || _state == PlayerState.paused))
            Text(
              'توقيت الآيات غير متاح لهذه النسخة الصوتية',
              style: TextStyle(color: c.secondary, fontSize: 12),
            ),
        ],
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            PopupMenuButton<double>(
              enabled: !_busy,
              tooltip: 'سرعة التلاوة',
              initialValue: _speed,
              onSelected: (v) => _action(
                () => _enqueue(() async {
                  if (_state == PlayerState.playing ||
                      _state == PlayerState.paused)
                    await _player.setPlaybackRate(v);
                  if (mounted) {
                    setState(() => _speed = v);
                    _syncMedia();
                  }
                }),
                'تعذّر ضبط سرعة التلاوة.',
              ),
              itemBuilder: (_) => [
                for (final v in [0.75, 1.0, 1.25, 1.5])
                  PopupMenuItem(
                    value: v,
                    child: Text('${v}×', textDirection: TextDirection.ltr),
                  ),
              ],
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: c.paper,
                  border: Border.all(color: c.rule),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.speed, size: 18, color: quranEmerald),
                    const SizedBox(width: 6),
                    Text(
                      '${_speed}×',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: c.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Icon(Icons.expand_more_rounded, size: 17),
                  ],
                ),
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: c.ink,
                backgroundColor: c.paper,
                minimumSize: const Size(48, 48),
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
        if (_download != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _progress),
          Text(
            _expectedBytes == null
                ? 'جاري تنزيل التلاوة. خلّي الصفحة مفتوحة.'
                : 'جاري تنزيل التلاوة (${(_expectedBytes! / (1024 * 1024)).toStringAsFixed(1)} م.ب). خلّي الصفحة مفتوحة.',
            style: TextStyle(color: c.ink),
          ),
        ],
        if (_error != null)
          Text(_error!, style: TextStyle(color: c.palette.danger)),
      ],
    );
  }
}
