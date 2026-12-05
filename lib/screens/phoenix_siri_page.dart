import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../widgets/app_poller.dart';
import '../theme/app_theme.dart';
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

    final stateLabel = switch (effectiveState) {
      'listening' => 'أسمعك الآن…',
      'thinking' => 'جاري التفكير…',
      'speaking' => 'فينكس يتحدث',
      _ => 'جاهز لمحادثتك',
    };

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF061B15),
            Color(0xFF0A2A22),
            Color(0xFF0D2030),
          ],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                PressableScale(
                  onTap: widget.onBack,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
                const Spacer(),
                Column(
                  children: [
                    const Text(
                      'فينكس',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF28C692).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF28C692).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        stateLabel,
                        style: const TextStyle(
                          color: Color(0xFF8FF5CC),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                PressableScale(
                  onTap: _openSettingsSheet,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                const SizedBox(height: 6),
                Center(
                  child: GestureDetector(
                    onTap: _askVoice,
                    child: SizedBox(
                      width: 200,
                      height: 200,
                      child: reduceMotion
                          ? CustomPaint(
                              painter: _AuroraOrbPainter(
                                phase: 0.25,
                                state: effectiveState,
                                level: level,
                              ),
                            )
                          : AnimatedBuilder(
                              animation: _orbController,
                              builder: (context, _) => CustomPaint(
                                painter: _AuroraOrbPainter(
                                  phase: _orbController.value,
                                  state: effectiveState,
                                  level: level,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (userText.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Text(
                      userText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ),
                if (answerText.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E3D31).withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF28C692).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          answerText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFE3F5EE),
                            fontSize: 15.5,
                            height: 1.55,
                          ),
                        ),
                        if (answerText.contains('مفتاح')) ...[
                          const SizedBox(height: 12),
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
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        const Text(
                          'اضغط على الدائرة وتحدث بصوتك، أو اكتب سؤالك بالأسفل',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFB3CEC3),
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: _quickPrompts
                              .map(
                                (prompt) => PressableScale(
                                  onTap: () => _askText(prompt),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.09),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      prompt,
                                      style: const TextStyle(
                                        color: Color(0xFF9AF5CF),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                if (pendingAction) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: () => RelayApi.phoenixConfirm(true),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('تأكيد الإرسال'),
                      ),
                      const SizedBox(width: 10),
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
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.25),
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        style: const TextStyle(color: Colors.white),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _askText(),
                        decoration: InputDecoration(
                          hintText: 'اسأل فينكس كتابة…',
                          hintStyle: const TextStyle(color: Color(0xFF8CA99E)),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.08),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PressableScale(
                      onTap: () {
                        if (!_sending) _askText();
                      },
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFF199D77),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          _sending
                              ? Icons.hourglass_top_rounded
                              : Icons.send_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _OrbControlButton(
                      icon: Icons.mic_rounded,
                      label: 'تحدث',
                      color: const Color(0xFF16A37A),
                      onTap: _askVoice,
                    ),
                    const SizedBox(width: 14),
                    _OrbControlButton(
                      icon: Icons.stop_rounded,
                      label: 'إيقاف',
                      color: const Color(0xFFC83E38),
                      onTap: () {
                        RelayApi.phoenixStop();
                        setState(() => _localState = 'idle');
                      },
                    ),
                    const SizedBox(width: 14),
                    _OrbControlButton(
                      icon: Icons.open_in_full_rounded,
                      label: 'شاشة كاملة',
                      color: Colors.white.withValues(alpha: 0.16),
                      onTap: RelayApi.openPhoenixScreen,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbControlButton extends StatelessWidget {
  const _OrbControlButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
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
