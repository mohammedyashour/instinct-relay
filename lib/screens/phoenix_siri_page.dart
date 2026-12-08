import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../widgets/app_poller.dart';
import '../theme/app_style.dart';
import '../theme/app_theme.dart';
import '../theme/relay_scale.dart';
import '../widgets/ui_kit.dart';

class PhoenixSiriPage extends StatefulWidget {
  const PhoenixSiriPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<PhoenixSiriPage> createState() => _PhoenixSiriPageState();
}

class _PhoenixSiriPageState extends State<PhoenixSiriPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _orbController;
  final _textController = TextEditingController();
  AppPoller? _poller;

  Map<String, dynamic> _state = {};
  String _localState = 'idle';
  String _localUser = '';
  String _localAnswer = '';
  bool _sending = false;
  bool _creditsDeclined = false;
  String _lastQuestion = '';

  static const _quickPrompts = [
    'رتب لي مهام اليوم باختصار',
    'كم باقي على الصلاة القادمة؟',
    'حط منبه بعد 15 دقيقة',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
    _load();
    _poller = AppPoller(const Duration(milliseconds: 1000), _load);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopMic(); // the mic belongs to this page only
    _poller?.dispose();
    _orbController.dispose();
    _textController.dispose();
    super.dispose();
  }

  /// Privacy: stop and release the microphone (and the always-listening service) whenever this page is left or the app goes to the background.
  void _stopMic() {
    RelayApi.phoenixToggleListen(false).catchError((_) => false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _stopMic();
  }

  Future<void> _load() async {
    try {
      final res = await RelayApi.phoenixState();
      if (!mounted) return;
      setState(() => _state = res);
    } catch (_) {}
  }

  /// The built-in default API (free daily Gemini credits) is what answers
  /// unless the user saved an own key in the settings sheet. The privacy
  /// notice is still shown once, before the first question goes online.
  /// Returns false only if the user declined it (the native message then
  /// explains and the page offers the default API again).
  Future<bool> _ensureDefaultApi() async {
    if ((_state['gemKey']?.toString() ?? '').trim().isNotEmpty) return true;
    if ((_state['aiKey']?.toString() ?? '').trim().isNotEmpty) return true;
    try {
      final dash = await RelayApi.dashboard();
      if (dash['creditsOptIn'] == true) return true;
    } catch (_) {
      return true; // cannot tell: let native decide, never block the user
    }
    if (_creditsDeclined || !mounted) return false;
    final ok = await _confirmCredits(context);
    if (ok != true) {
      _creditsDeclined = true;
      return false;
    }
    try {
      await RelayApi.preference('creditsOptIn', true);
    } catch (_) {}
    return true;
  }

  Future<void> _useDefaultApi() async {
    _creditsDeclined = false;
    if (!await _ensureDefaultApi()) return;
    final q = _lastQuestion;
    if (q.isNotEmpty) {
      await _askText(q);
    } else {
      setState(() => _localAnswer = '');
    }
  }

  Future<void> _askVoice() async {
    HapticFeedback.mediumImpact();
    await _ensureDefaultApi();
    final ok = await RelayApi.phoenixAskVoice();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يحتاج فينكس إذن الميكروفون للاستماع إليك.'),
        ),
      );
    }
    await _load();
  }

  Future<void> _askText([String? preset]) async {
    final q = (preset ?? _textController.text).trim();
    if (q.isEmpty || _sending) return;
    if (preset == null) _textController.clear();
    _lastQuestion = q;
    HapticFeedback.lightImpact();
    await _ensureDefaultApi();
    if (!mounted) return;
    setState(() {
      _sending = true;
      _localState = 'thinking';
      _localUser = q;
      _localAnswer = '';
    });
    final res = await RelayApi.phoenixAskText(q, speak: true);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _localState = res['ok'] == true ? 'speaking' : 'idle';
      _localAnswer = (res['answer'] ?? res['error'] ?? '').toString();
    });
  }

  Future<bool?> _confirmCredits(BuildContext ctx) => showDialog<bool>(
        context: ctx,
        builder: (dctx) => AlertDialog(
          title: const Text('رصيد Gemini المجاني'),
          content: const Text(
            'نص سؤالك يُرسل إلى خادمنا وإلى Google Gemini عشان يجاوب. يشتغل أونلاين فقط، وما يُستخدم أبداً بالوضع المحلي. إذا أضفت مفتاح Gemini الخاص فيك بينستخدم هو بدل الرصيد ولا ينقص رصيدك.',
            style: TextStyle(height: 1.5),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dctx, true), child: const Text('موافق، فعّل')),
          ],
        ),
      );

  Widget _brainRow(
    BuildContext ctx,
    RelayPalette p, {
    required bool offline,
    required String label,
    required bool hasModels,
    required ValueChanged<bool> onMode,
    required VoidCallback onPick,
  }) {
    return Container(
      key: const Key('brainRow'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('العقل (الذكاء)', style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('API مدمج')),
              ButtonSegment(value: true, label: Text('نموذج أوفلاين')),
            ],
            selected: {offline},
            onSelectionChanged: (v) => onMode(v.first),
          ),
          const SizedBox(height: 8),
          if (!offline)
            Text(
              'يجاوب عبر الـ API المدمج (Gemini) وهذا يحتاج إنترنت.',
              style: TextStyle(color: p.muted, fontSize: 12, height: 1.45),
            )
          else ...[
            Text(
              label.isEmpty
                  ? (hasModels ? 'ما اخترت نموذج بعد.' : 'ما في نموذج محادثة منزّل. نزّل واحد من صفحة النماذج.')
                  : 'النموذج: $label',
              style: TextStyle(color: p.ink, fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'في الوضع الأوفلاين ما يتصل بـ Gemini أبداً. الصوت الأوفلاين الكامل يحتاج كمان نموذج فهم الكلام (Moonshine، رخصته غير تجارية).',
              style: TextStyle(color: p.muted, fontSize: 12, height: 1.45),
            ),
            if (hasModels)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const Key('pickOfflineModel'),
                  onPressed: onPick,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('اختر النموذج'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<String?> _pickModel(BuildContext ctx, List<Map<String, dynamic>> models, String current) {
    return showDialog<String>(
      context: ctx,
      builder: (dctx) => SimpleDialog(
        title: const Text('اختر نموذج المحادثة'),
        children: [
          for (final m in models)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dctx, m['key']?.toString()),
              child: Row(
                children: [
                  Icon(
                    m['key']?.toString() == current ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(m['label']?.toString() ?? '')),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openSettingsSheet() async {
    await _load();
    if (!mounted) return;
    final gemCtrl = TextEditingController(
      text: _state['gemKey']?.toString() ?? '',
    );
    final baseCtrl = TextEditingController(
      text: _state['aiBase']?.toString() ?? '',
    );
    final keyCtrl = TextEditingController(
      text: _state['aiKey']?.toString() ?? '',
    );
    final modelCtrl = TextEditingController(
      text: _state['aiModel']?.toString() ?? '',
    );
    var orusOn = _state['orusOn'] != false;
    var showText = _state['showText'] != false;
    var offlineMode = _state['offlineMode'] == true;
    var autoOffline = _state['autoOffline'] != false;
    var autoListen = _state['autoListen'] == true;
    var creditsOn = false;
    var chosenKey = '';
    var chosenLabel = '';
    var llmModels = <Map<String, dynamic>>[];
    try {
      final ms = await RelayApi.modelsState();
      chosenKey = ms['chosenLlm']?.toString() ?? '';
      llmModels = ((ms['models'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((m) => m['category'] == 'chat' && m['installed'] == true)
          .toList();
      for (final m in llmModels) {
        if (m['key']?.toString() == chosenKey) chosenLabel = m['label']?.toString() ?? '';
      }
    } catch (_) {}
    var creditsLeft = -1;
    var creditsLimit = 50;
    try {
      final dash = await RelayApi.dashboard();
      creditsOn = dash['creditsOptIn'] == true;
      creditsLeft = (dash['creditsLeft'] as num?)?.toInt() ?? -1;
      creditsLimit = (dash['creditsLimit'] as num?)?.toInt() ?? 50;
    } catch (_) {}
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final p = ctx.palette;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'إعدادات فينكس الصوتي',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'مفاتيح الذكاء الاصطناعي تُحفظ محلياً على جهازك فقط.',
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'الاستماع التلقائي («هاي فينكس»)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text('تشغيل المايك بالخلفية عند فتح التطبيق'),
                  value: autoListen,
                  onChanged: (v) async {
                    setSheet(() => autoListen = v);
                    await RelayApi.phoenixToggleListen(v);
                  },
                ),
                _brainRow(
                  ctx,
                  p,
                  offline: offlineMode,
                  label: chosenLabel,
                  hasModels: llmModels.isNotEmpty,
                  onMode: (v) async {
                    setSheet(() => offlineMode = v);
                    try {
                      await RelayApi.phoenixSaveConfig({'offlineMode': v});
                    } catch (_) {}
                  },
                  onPick: () async {
                    final key = await _pickModel(ctx, llmModels, chosenKey);
                    if (key == null) return;
                    await RelayApi.modelAction('select', key);
                    for (final m in llmModels) {
                      if (m['key']?.toString() == key) {
                        setSheet(() {
                          chosenKey = key;
                          chosenLabel = m['label']?.toString() ?? '';
                        });
                      }
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'الوضع المحلي بدون إنترنت',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text('استخدام النماذج المنزّلة على الجهاز'),
                  value: offlineMode,
                  onChanged: (v) => setSheet(() => offlineMode = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'التبديل التلقائي للأوفلاين عند انقطاع الشبكة',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  value: autoOffline,
                  onChanged: (v) => setSheet(() => autoOffline = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'صوت Orus الطبيعي',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  value: orusOn,
                  onChanged: (v) => setSheet(() => orusOn = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'إظهار النص على شاشة فينكس العائمة',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  value: showText,
                  onChanged: (v) => setSheet(() => showText = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'رصيد Gemini المجاني',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    creditsLeft >= 0
                        ? '$creditsLimit رد يومياً بدون مفتاح · المتبقي اليوم: $creditsLeft من $creditsLimit'
                        : '$creditsLimit رد يومياً بدون مفتاح',
                  ),
                  value: creditsOn,
                  onChanged: (v) async {
                    if (v) {
                      final ok = await _confirmCredits(ctx);
                      if (ok != true) return;
                    }
                    setSheet(() => creditsOn = v);
                    try {
                      await RelayApi.preference('creditsOptIn', v);
                    } catch (_) {}
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: gemCtrl,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'مفتاح Gemini الخاص (اختياري)',
                    helperText: 'اتركه فاضي لاستخدام الـ API الافتراضي المدمج',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: modelCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'النموذج',
                    hintText: _state['defaultModel']?.toString() ?? '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: baseCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'رابط مزود OpenAI (اختياري)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: keyCtrl,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'مفتاح المزود البديل (اختياري)',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: RelayApi.openPhoenixSettings,
                        child: const Text('الإعدادات المتقدمة'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          await RelayApi.phoenixSaveConfig({
                            'gemKey': gemCtrl.text,
                            'aiBase': baseCtrl.text,
                            'aiKey': keyCtrl.text,
                            'aiModel': modelCtrl.text,
                            'orusOn': orusOn,
                            'showText': showText,
                            'offlineMode': offlineMode,
                            'autoOffline': autoOffline,
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _load();
                        },
                        child: const Text('حفظ'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    // Controllers are NOT disposed here: the sheet is still animating out and its TextFields still listen to them
    // (disposing them caused the red "_dependents.isEmpty" assertion screen). They have no other listeners and are garbage collected.
  }

  // ----------------------------------------------------------- design UI

  static const _gold = Color(0xFFD8B04A);
  static const _emeraldLine = Color(0xFF2FBF8F);

  Widget _asset(String name, double size, {Widget? fallback}) => Image.asset(
    'assets/images/design/$name.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    errorBuilder: (context, error, stack) => fallback ?? SizedBox(width: size, height: size),
  );

  Widget _glassCircle(double sc, IconData icon, VoidCallback onTap, {Key? key}) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 64 * sc,
        height: 64 * sc,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF0E2A22),
          border: Border.all(color: _emeraldLine.withValues(alpha: 0.35), width: 2),
        ),
        child: Icon(icon, color: const Color(0xFFE3F5EE), size: 36 * sc),
      ),
    );
  }

  Widget _statusChip(double sc, String state, bool offline) {
    late final String label;
    late final IconData icon;
    Color fill = const Color(0xFF0E3D31);
    Color border = _emeraldLine.withValues(alpha: 0.55);
    Color fg = Colors.white;
    final bool offlineIdle = offline && state == 'idle';
    if (offlineIdle) {
      label = 'أوفلاين - نموذج محلي';
      icon = Icons.download_rounded;
      fill = const Color(0xFF0C241D);
      border = Colors.white.withValues(alpha: 0.22);
    } else {
      switch (state) {
        case 'listening':
          label = 'بسمعك...';
          icon = Icons.graphic_eq_rounded;
        case 'thinking':
          label = 'جاري التفكير...';
          icon = Icons.graphic_eq_rounded;
          fill = const Color(0xFF3A2F10);
          border = _gold;
          fg = const Color(0xFFF6D45C);
        case 'speaking':
          label = 'فينكس يتحدث';
          icon = Icons.graphic_eq_rounded;
          fill = const Color(0xFFF6D45C);
          border = const Color(0xFFF6D45C);
          fg = const Color(0xFF3A2A00);
        default:
          label = 'جاهز لمحادثتك';
          icon = Icons.graphic_eq_rounded;
      }
    }
    return Container(
      key: Key('phoenix_chip_${offlineIdle ? 'offline' : state}'),
      height: 80 * sc,
      padding: EdgeInsets.symmetric(horizontal: 36 * sc),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(40 * sc),
        border: Border.all(color: border, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg, size: 44 * sc),
          SizedBox(width: 14 * sc),
          Text(
            label,
            style: TextStyle(fontSize: 30 * sc, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }

  Widget _orbStack(double sc, String state, bool offline, double level, bool reduceMotion) {
    final orbName = (offline && state == 'idle') ? 'offline' : state;
    final known = const {'idle', 'listening', 'thinking', 'speaking', 'offline'};
    final asset = known.contains(orbName) ? orbName : 'idle';
    final orbSize = 345 * sc;
    Widget layers(double t) {
      final pulse = state == 'listening'
          ? 1.0 + 0.03 * math.sin(t * 2 * math.pi) + 0.08 * level.clamp(0.0, 1.0)
          : (state == 'speaking' ? 1.0 + 0.025 * math.sin(t * 4 * math.pi) : 1.0);
      final spin = state == 'thinking' ? t * 2 * math.pi : 0.0;
      return Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Transform.rotate(
            angle: t * 2 * math.pi * 0.15,
            child: _asset('ph_sparkles', 700 * sc),
          ),
          Transform.scale(scale: pulse, child: _asset('ph_rings', 581 * sc)),
          Transform.rotate(
            angle: spin,
            child: Transform.scale(
              scale: pulse,
              child: Image.asset(
                AppStyles.hero(context.appStyleId, 'ph_orb_$asset'),
                key: Key('phoenix_orb_$asset'),
                width: orbSize,
                height: orbSize,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) => SizedBox(
                  width: orbSize,
                  height: orbSize,
                  child: CustomPaint(
                    painter: _AuroraOrbPainter(phase: t, state: state, level: level),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return GestureDetector(
      key: const Key('phoenix_orb'),
      onTap: _askVoice,
      child: SizedBox(
        width: 700 * sc,
        height: 600 * sc,
        child: Center(
          child: reduceMotion
              ? layers(0.25)
              : AnimatedBuilder(animation: _orbController, builder: (context, _) => layers(_orbController.value)),
        ),
      ),
    );
  }

  Widget _foxCard(double sc, String userText, String answerText) {
    final hasAnswer = answerText.isNotEmpty;
    final main = hasAnswer ? answerText : 'كل شيء تحت السيطرة،\nأنا هنا لمساعدتك دائماً.';
    final sub = userText.isNotEmpty ? userText : 'كيف يمكنني مساعدتك الآن؟';
    return Container(
      key: const Key('phoenix_fox_card'),
      constraints: BoxConstraints(minHeight: 256 * sc),
      padding: EdgeInsets.fromLTRB(28 * sc, 30 * sc, 26 * sc, 26 * sc),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50 * sc),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF102A24), Color(0xFF0A1C17)],
        ),
        border: Border.all(color: _gold.withValues(alpha: 0.8), width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 134 * sc,
            height: 134 * sc,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _gold, width: 2),
            ),
            padding: EdgeInsets.all(3 * sc),
            child: ClipOval(
              child: Image.asset(
                'assets/images/design/ph_fox_card.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) =>
                    Container(color: const Color(0xFF1B8F5A), child: const Icon(Icons.pets_rounded, color: Colors.white)),
              ),
            ),
          ),
          SizedBox(width: 22 * sc),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'فينكس',
                  style: TextStyle(fontSize: 32 * sc, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                SizedBox(height: 8 * sc),
                Text(
                  main,
                  key: const Key('phoenix_main_text'),
                  maxLines: hasAnswer ? 8 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 32 * sc,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 10 * sc),
                Text(
                  sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 26 * sc, color: const Color(0xFF9AA8A2)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _promptChip(double sc, String text, IconData icon) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _askText(text),
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 96 * sc,
          padding: EdgeInsets.symmetric(horizontal: 14 * sc),
          decoration: BoxDecoration(
            color: const Color(0xFF0C2A22),
            borderRadius: BorderRadius.circular(48 * sc),
            border: Border.all(color: _emeraldLine.withValues(alpha: 0.5), width: 2),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF8FF5CC), size: 40 * sc),
              SizedBox(width: 10 * sc),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 24 * sc, height: 1.25, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionButton(
    double sc, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required List<Color> colors,
    required Color border,
    Color iconColor = Colors.white,
    Color textColor = Colors.white,
  }) {
    return Expanded(
      child: GestureDetector(
        key: key,
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 95 * sc,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40 * sc),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
            ),
            border: Border.all(color: border, width: 2),
          ),
          padding: EdgeInsets.symmetric(horizontal: 12 * sc),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: iconColor, size: 42 * sc),
                SizedBox(width: 10 * sc),
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 30 * sc, fontWeight: FontWeight.w800, color: textColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final remoteState = _state['state']?.toString() ?? 'idle';
    final effectiveState = _sending
        ? 'thinking'
        : (remoteState != 'idle' ? remoteState : _localState);
    final userText = (_state['user']?.toString() ?? '').isNotEmpty
        ? _state['user'].toString()
        : _localUser;
    final answerText = (_state['answer']?.toString() ?? '').isNotEmpty
        ? _state['answer'].toString()
        : _localAnswer;
    final level = (_state['level'] as num?)?.toDouble() ?? 0.0;
    final pendingAction = _state['pendingAction'] == true;
    final offline = _state['offlineMode'] == true;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/design/ph_bg.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF061B15), Color(0xFF0A2A22), Color(0xFF05140F)],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final sc = math
                  .min(box.maxWidth / kDesignWidth, box.maxHeight / 1429)
                  .clamp(0.3, 1.1)
                  .toDouble();
              final side = math.max(0.0, (box.maxWidth - kDesignWidth * sc) / 2) + 34 * sc;
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: side),
                child: Column(
                  children: [
                    SizedBox(height: 22 * sc),
                    SizedBox(
                      height: 70 * sc,
                      child: Row(
                        children: [
                          _glassCircle(sc, Icons.chevron_right_rounded, widget.onBack, key: const Key('phoenix_back')),
                          Expanded(
                            child: Text(
                              'فينكس',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 50 * sc,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          _glassCircle(sc, Icons.settings_rounded, _openSettingsSheet, key: const Key('phoenix_settings')),
                        ],
                      ),
                    ),
                    SizedBox(height: 14 * sc),
                    _statusChip(sc, effectiveState, offline),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _orbStack(sc, effectiveState, offline, level, reduceMotion),
                      ),
                    ),
                    _foxCard(sc, userText, answerText),
                    if (answerText.contains('مفتاح'))
                      Padding(
                        padding: EdgeInsets.only(top: 10 * sc),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10 * sc,
                          children: [
                            FilledButton.icon(
                              key: const Key('useDefaultApi'),
                              onPressed: _useDefaultApi,
                              icon: const Icon(Icons.bolt_rounded),
                              label: const Text('استخدم الـ API الافتراضي'),
                            ),
                            TextButton(
                              onPressed: _openSettingsSheet,
                              child: const Text('عندي مفتاحي الخاص'),
                            ),
                          ],
                        ),
                      ),
                    if (pendingAction)
                      Padding(
                        padding: EdgeInsets.only(top: 10 * sc),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: () => RelayApi.phoenixConfirm(true),
                              icon: const Icon(Icons.check_rounded),
                              label: const Text('تأكيد الإرسال'),
                            ),
                            SizedBox(width: 10 * sc),
                            OutlinedButton.icon(
                              onPressed: () => RelayApi.phoenixConfirm(false),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFFFB4AB),
                                side: const BorderSide(color: Color(0x66FFB4AB)),
                              ),
                              icon: const Icon(Icons.close_rounded),
                              label: const Text('إلغاء'),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(height: 32 * sc),
                    Row(
                      children: [
                        _promptChip(sc, _quickPrompts[0], Icons.checklist_rounded),
                        SizedBox(width: 14 * sc),
                        _promptChip(sc, _quickPrompts[1], Icons.mosque_rounded),
                        SizedBox(width: 14 * sc),
                        _promptChip(sc, _quickPrompts[2], Icons.alarm_rounded),
                      ],
                    ),
                    SizedBox(height: 44 * sc),
                    SizedBox(
                      height: 88 * sc,
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A1C17),
                                borderRadius: BorderRadius.circular(44 * sc),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 2),
                              ),
                              padding: EdgeInsets.symmetric(horizontal: 24 * sc),
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, color: const Color(0xFF8CA99E), size: 38 * sc),
                                  SizedBox(width: 12 * sc),
                                  Expanded(
                                    child: TextField(
                                      key: const Key('phoenix_input'),
                                      controller: _textController,
                                      style: TextStyle(color: Colors.white, fontSize: 28 * sc),
                                      textInputAction: TextInputAction.send,
                                      onSubmitted: (_) => _askText(),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        hintText: 'اسأل فينكس كتابة...',
                                        hintStyle: TextStyle(color: const Color(0xFF8CA99E), fontSize: 28 * sc),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(width: 16 * sc),
                          // Send button (sits where the mockup shows its round action button).
                          GestureDetector(
                            key: const Key('phoenix_send'),
                            onTap: () {
                              if (!_sending) _askText();
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: 84 * sc,
                              height: 84 * sc,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFF0E3D31),
                                border: Border.all(color: _emeraldLine.withValues(alpha: 0.6), width: 2),
                              ),
                              child: Icon(
                                _sending ? Icons.hourglass_top_rounded : Icons.send_rounded,
                                color: const Color(0xFF8FF5CC),
                                size: 40 * sc,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 36 * sc),
                    Row(
                      children: [
                        _actionButton(
                          sc,
                          key: const Key('phoenix_talk'),
                          icon: Icons.mic_rounded,
                          label: 'تحدث',
                          onTap: _askVoice,
                          colors: const [Color(0xFF1FA77D), Color(0xFF0E7C59)],
                          border: const Color(0xFF4FE0B0),
                          iconColor: const Color(0xFFE3FFF3),
                        ),
                        SizedBox(width: 14 * sc),
                        _actionButton(
                          sc,
                          key: const Key('phoenix_stop'),
                          icon: Icons.stop_rounded,
                          label: 'إيقاف',
                          onTap: () {
                            RelayApi.phoenixStop();
                            setState(() => _localState = 'idle');
                          },
                          colors: const [Color(0xFF4A1F1F), Color(0xFF331414)],
                          border: const Color(0xFFE5645A),
                          iconColor: const Color(0xFFFF7A70),
                        ),
                        SizedBox(width: 14 * sc),
                        _actionButton(
                          sc,
                          key: const Key('phoenix_fullscreen'),
                          icon: Icons.fullscreen_rounded,
                          label: 'شاشة كاملة',
                          onTap: RelayApi.openPhoenixScreen,
                          colors: const [Color(0xFF10211C), Color(0xFF0A1511)],
                          border: Colors.white.withValues(alpha: 0.18),
                        ),
                      ],
                    ),
                    SizedBox(height: 26 * sc),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AuroraOrbPainter extends CustomPainter {
  _AuroraOrbPainter({
    required this.phase,
    required this.state,
    required this.level,
  });

  final double phase;
  final String state;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final t = phase * math.pi * 2;
    final intensity = switch (state) {
      'listening' => 0.35 + level * 0.65,
      'speaking' => 0.55 + 0.2 * math.sin(t * 3),
      'thinking' => 0.6,
      _ => 0.22,
    };

    final baseRadius = math.min(size.width, size.height) * (0.25 + 0.08 * intensity);

    // Outer ambient ring
    canvas.drawCircle(
      Offset(cx, cy),
      baseRadius * (1.42 + 0.08 * math.sin(t * 2)),
      Paint()
        ..color = const Color(0xFF28C692).withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    const colors = [
      Color(0xFF28C692),
      Color(0xFF38BDF8),
      Color(0xFF14B8A6),
      Color(0xFF818CF8),
    ];

    final speed = state == 'thinking' ? 2.0 : 1.0;
    for (var i = 0; i < 4; i++) {
      final a = t * speed + i * math.pi / 2;
      final ox = math.cos(a) * baseRadius * 0.44;
      final oy = math.sin(a * 1.3) * baseRadius * 0.36;
      final r = baseRadius * (1.05 + 0.12 * math.sin(t * 2 + i));
      final center = Offset(cx + ox, cy + oy);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            colors[i].withValues(alpha: 0.72),
            colors[i].withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r));
      canvas.drawCircle(center, r, paint);
    }

    final coreRadius = baseRadius * 0.75;
    canvas.drawCircle(
      Offset(cx, cy),
      coreRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.68),
            const Color(0xFF7AF0BE).withValues(alpha: 0.15),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: coreRadius)),
    );
  }

  @override
  bool shouldRepaint(covariant _AuroraOrbPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.state != state ||
      oldDelegate.level != level;
}
