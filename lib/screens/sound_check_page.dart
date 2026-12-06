import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../services/dance_sounds.dart';
import '../services/fanak_wardrobe.dart';
import '../services/relay_api.dart';
import '../services/sfx.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Sound test bench: one button per sound asset so every WAV can be verified
/// on a real phone. Every sound can play on the MEDIA path or the ALARM path
/// (the adhan alarm uses the alarm stream, so both need ears).
class SoundCheckPage extends StatefulWidget {
  const SoundCheckPage({super.key});

  @override
  State<SoundCheckPage> createState() => _SoundCheckPageState();
}

class _SoundCheckPageState extends State<SoundCheckPage> {
  final AudioPlayer _media = AudioPlayer()
    ..setPlayerMode(PlayerMode.lowLatency);
  final AudioPlayer _alarm = AudioPlayer()
    ..setPlayerMode(PlayerMode.lowLatency)
    ..setAudioContext(
      AudioContext(
        android: AudioContextAndroid(usageType: AndroidUsageType.alarm),
      ),
    );

  bool _alarmPath = false;
  String _adhanVoice = 'cc0';
  bool _adhanPlaying = false;
  bool _adhanAlarmPlaying = false;

  static const _gameLabels = <String, String>{
    'win': 'فوز 🏆',
    'loss': 'خسارة',
    'draw': 'تعادل',
    'xo_tap': 'إكس أو — لمسة',
    'chess_move': 'شطرنج — نقلة',
    'chess_capture': 'شطرنج — أسر',
    'bingo_daub': 'بينغو — تأشيرة',
    'bingo_line': 'بينغو — سطر',
    'mem_flip': 'ذاكرة — قلب ورقة',
    'mem_match': 'ذاكرة — مطابقة',
    'mem_mismatch': 'ذاكرة — خطأ',
  };

  @override
  void initState() {
    super.initState();
    _loadAdhanVoice();
  }

  Future<void> _loadAdhanVoice() async {
    try {
      final d = await RelayApi.dashboard();
      final v = d['adhanVoice']?.toString();
      if (v != null && v.isNotEmpty && mounted) {
        setState(() => _adhanVoice = v);
      }
    } catch (_) {
      // Keep the default voice.
    }
  }

  @override
  void dispose() {
    _media.dispose().catchError((_) {});
    _alarm.dispose().catchError((_) {});
    super.dispose();
  }

  void _play(String asset) {
    final player = _alarmPath ? _alarm : _media;
    _media.stop().catchError((_) {});
    _alarm.stop().catchError((_) {});
    player.play(AssetSource(asset)).catchError((_) {});
  }

  Future<void> _toggleAdhan() async {
    if (_adhanPlaying) {
      await RelayApi.adhanStopPreview();
      if (mounted) setState(() => _adhanPlaying = false);
      return;
    }
    final ok = await RelayApi.adhanPreview(_adhanVoice);
    if (mounted) setState(() => _adhanPlaying = ok);
  }

  Future<void> _toggleAdhanAlarm() async {
    if (_adhanAlarmPlaying) {
      await RelayApi.adhanStopPreview();
      if (mounted) setState(() => _adhanAlarmPlaying = false);
      return;
    }
    final ok = await RelayApi.adhanPreviewAlarm(_adhanVoice);
    if (mounted) setState(() => _adhanAlarmPlaying = ok);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dances = kFanakDances.where((m) => m.dance != FanakDance.idle);
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Row(
              children: [
                RoundBackButton(onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const PageHeader(
              title: 'فحص الأصوات',
              subtitle: 'جرّب كل صوت بالتطبيق قبل ما يوصل للعب',
              padding: EdgeInsets.fromLTRB(2, 4, 2, 14),
            ),
            Text(
              'مسار التشغيل',
              style: TextStyle(
                color: p.ink,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('snd_stream_media'),
                  label: const Text('ميديا 🎵'),
                  selected: !_alarmPath,
                  onSelected: (_) => setState(() => _alarmPath = false),
                ),
                ChoiceChip(
                  key: const Key('snd_stream_alarm'),
                  label: const Text('منبّه ⏰'),
                  selected: _alarmPath,
                  onSelected: (_) => setState(() => _alarmPath = true),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _alarmPath
                  ? 'مسار المنبّه: نفس المسار اللي يشتغل عليه الأذان الحقيقي (مستوى صوت المنبهات).'
                  : 'مسار الميديا: المسار العادي لأصوات الألعاب والرقصات.',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            _section(p, 'أصوات الرقصات 🦊'),
            for (final m in dances)
              _soundButton(
                p,
                key: Key('snd_dance_${m.dance.name}'),
                label: '${m.emoji} ${m.name}',
                onTap: () => _play(DanceSounds.assets[m.dance.name]!),
              ),
            const SizedBox(height: 16),
            _section(p, 'أصوات الألعاب 🎮'),
            for (final e in _gameLabels.entries)
              _soundButton(
                p,
                key: Key('snd_${e.key}'),
                label: e.value,
                onTap: () => _play(Sfx.assets[e.key]!),
              ),
            const SizedBox(height: 16),
            _section(p, 'الأذان 🕌'),
            SurfaceCard(
              key: const Key('snd_adhan_media'),
              margin: const EdgeInsets.only(bottom: 10),
              onTap: _toggleAdhan,
              child: Row(
                children: [
                  Icon(
                    _adhanPlaying
                        ? Icons.stop_circle_rounded
                        : Icons.play_circle_fill_rounded,
                    color: p.emerald,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _adhanPlaying
                          ? 'إيقاف معاينة الأذان'
                          : 'معاينة الأذان (مسار الميديا، الصوت: $_adhanVoice)',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SurfaceCard(
              key: const Key('snd_adhan_alarm'),
              margin: const EdgeInsets.only(bottom: 10),
              onTap: _toggleAdhanAlarm,
              child: Row(
                children: [
                  Icon(
                    _adhanAlarmPlaying
                        ? Icons.stop_circle_rounded
                        : Icons.alarm_rounded,
                    color: p.emerald,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _adhanAlarmPlaying
                          ? 'إيقاف معاينة المنبّه'
                          : 'معاينة الأذان (مسار المنبّه ⏰، الصوت: $_adhanVoice)',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'معاينة المنبّه بتشتغل على نفس مسار الأذان الحقيقي: بترفع صوت المنبهات لـ 70% مؤقتاً إذا كان أنزل، وترجعه بعد المعاينة (~8 ثواني).',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(RelayPalette p, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: TextStyle(
        color: p.ink,
        fontSize: 15,
        fontWeight: FontWeight.w900,
      ),
    ),
  );

  Widget _soundButton(
    RelayPalette p, {
    required Key key,
    required String label,
    required VoidCallback onTap,
  }) {
    return SurfaceCard(
      key: key,
      margin: const EdgeInsets.only(bottom: 10),
      onTap: onTap,
      child: Row(
        children: [
          Icon(Icons.volume_up_rounded, color: p.emerald, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: p.ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
