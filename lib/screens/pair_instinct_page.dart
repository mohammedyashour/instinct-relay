import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/link_token.dart';
import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class PairInstinctPage extends StatefulWidget {
  const PairInstinctPage({
    super.key,
    required this.onDone,
    this.onSkip,
    this.onBack,
    this.isOnboarding = true,
  });

  final VoidCallback onDone;
  final VoidCallback? onSkip;
  final VoidCallback? onBack;
  final bool isOnboarding;

  @override
  State<PairInstinctPage> createState() => _PairInstinctPageState();
}

class _PairInstinctPageState extends State<PairInstinctPage> {
  bool _busy = false;
  String? _blob;
  Uint8List? _qrPng;
  String? _message;
  bool _isError = false;
  Timer? _rotate;
  static const int _lifeSec = 300; // the code lives 5 minutes, then a new one replaces it and the old one is dead
  int _left = _lifeSec;
  bool _refreshing = false;
  bool _checkingLink = true;
  bool _linked = false;
  bool _linkDone = false;

  @override
  void initState() {
    super.initState();
    _guardAlreadyLinked();
  }

  /// The QR flow must never show on an already-linked device: check the live
  /// link state first, show the linked state briefly, then leave the page.
  Future<void> _guardAlreadyLinked() async {
    final st = await RelayApi.linkState().catchError((_) => 'none');
    if (!mounted) return;
    if (st != 'linked') {
      setState(() => _checkingLink = false);
      return;
    }
    setState(() {
      _checkingLink = false;
      _linked = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      if (widget.isOnboarding) {
        widget.onDone();
      } else {
        (widget.onBack ?? widget.onDone)();
      }
    });
  }

  @override
  void dispose() {
    _rotate?.cancel();
    super.dispose();
  }

  /// The QR is short-lived and single-use: while Instinct has not consumed it, a new one replaces it every 5 minutes (the old one dies);
  /// once consumed the rotation stops. Leaving the page stops it too and the phone revokes the pending code by itself.
  /// Hard rule: a newer token is never issued once the link is confirmed - the
  /// live link state is checked right before every re-issue, because a pending
  /// flag can stay true for a few seconds after redemption.
  void _startRotation() {
    _rotate?.cancel();
    _left = _lifeSec;
    _rotate = Timer.periodic(const Duration(seconds: 1), (_) => _tickRotation());
  }

  void _finishLinked() {
    _linkDone = true;
    _rotate?.cancel();
    if (!mounted) return;
    setState(() {
      _blob = null;
      _qrPng = null;
      _isError = false;
      _message = 'تم الربط مع إنستينكت.';
    });
  }

  Future<void> _tickRotation() async {
    if (!mounted || _refreshing || _linkDone) return;
    setState(() => _left = _left > 0 ? _left - 1 : 0);
    // every 3 s: has Instinct redeemed the code (or has it died)?
    if (_left % 3 != 0 && _left > 0) return;
    _refreshing = true;
    try {
      final pending = await RelayApi.bootPending().catchError((_) => false);
      if (!mounted || _linkDone) return;
      if (!pending) {
        _rotate?.cancel();
        final st = await RelayApi.linkState().catchError((_) => 'none');
        if (!mounted || _linkDone) return;
        if (st == 'linked') {
          _finishLinked();
        } else {
          setState(() {
            _blob = null;
            _qrPng = null;
            _isError = true;
            _message =
                'ما اكتمل الربط: الرمز انتهى قبل ما تستلمه إنستينكت. أنشئ رمزاً جديداً وأرسله.';
          });
        }
        return;
      }
      if (_left > 0) return;
      // About to issue a newer token: re-read the live link state first so a
      // just-completed link is never killed by a rotation.
      final st = await RelayApi.linkState().catchError((_) => 'unknown');
      if (!mounted || _linkDone) return;
      if (st == 'linked') {
        _finishLinked();
        return;
      }
      final res = await LinkToken.issue('pair_rotate', force: true);
      if (!mounted || _linkDone || res['ok'] != true) return;
      final raw = res['qrPng'];
      Uint8List? bytes;
      if (raw is Uint8List) {
        bytes = raw;
      } else if (raw is List) {
        bytes = Uint8List.fromList(raw.cast<int>());
      }
      setState(() {
        _blob = res['blob']?.toString();
        _qrPng = bytes;
        _left = _lifeSec;
      });
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _generateQr() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    final st = await RelayApi.linkState().catchError((_) => 'unknown');
    if (!mounted) return;
    if (st == 'linked') {
      setState(() => _busy = false);
      _finishLinked();
      return;
    }
    final res = await LinkToken.issue('pair_generate');
    if (!mounted) return;
    final rawPng = res['qrPng'];
    Uint8List? bytes;
    if (rawPng is Uint8List) {
      bytes = rawPng;
    } else if (rawPng is List) {
      bytes = Uint8List.fromList(rawPng.cast<int>());
    }
    setState(() {
      _busy = false;
      if (res['ok'] == true && (res['blob']?.toString() ?? '').isNotEmpty) {
        _blob = res['blob'].toString();
        _qrPng = bytes;
        _startRotation();
        _message =
            'تم توليد رمز الربط! يتجدد تلقائياً كل 5 دقائق (والقديم يموت) ولا يُستخدم إلا مرة واحدة، أبقِ هذه الصفحة مفتوحة وأرسله الآن إلى محادثتك مع إنستينكت على واتساب. بعد أن يقرأه إنستينكت يُستبدل بمفتاح جديد ولا يعود الرمز صالحاً.';
        _isError = false;
      } else {
        _message = res['message']?.toString() ?? 'تعذّر إنشاء رمز الربط.';
        _isError = true;
      }
    });
  }

  Future<void> _sendToWhatsApp() async {
    if (_blob == null) return;
    HapticFeedback.selectionClick();
    final ok = await RelayApi.sharePairQrWhatsApp(_blob!);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذّر فتح واتساب مباشرة، يمكنك نسخ الرمز يدوياً.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_checkingLink) {
      return Center(child: CircularProgressIndicator(color: p.emerald));
    }
    if (_linked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: SurfaceCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle_rounded, color: p.emerald, size: 44),
                const SizedBox(height: 10),
                Text(
                  'الجهاز مربوط',
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'المساعد مرتبط بهذا الجوال، لا حاجة لرمز QR جديد.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Row(
          children: [
            if (widget.onBack != null)
              RoundBackButton(onTap: widget.onBack),
            const Spacer(),
            if (widget.isOnboarding)
              StatusPill(
                label: 'الخطوة 2 من 2 · اختياري',
                color: p.emerald,
                icon: Icons.qr_code_2_rounded,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [p.heroStart, p.heroMid, p.heroEnd],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'ربط جوالك مع إنستينكت',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'اربط التطبيق مع محادثة إنستينكت على واتساب عبر رمز QR ليتمكن من تنفيذ أوامرك وتنبيهاتك مباشرة على جوالك.',
                style: TextStyle(
                  color: Color(0xFFD5EFE3),
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_blob == null)
          SurfaceCard(
            padding: const EdgeInsets.all(20),
            radius: RelayStyle.radiusCard,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StepTile(
                  number: '1',
                  text: 'اضغط على زر إنشاء رمز QR الخاص بجهازك.',
                ),
                const SizedBox(height: 10),
                _StepTile(
                  number: '2',
                  text: 'اضغط «إرسال إلى واتساب» واختر محادثتك مع إنستينكت.',
                ),
                const SizedBox(height: 10),
                _StepTile(
                  number: '3',
                  text: 'بمجرد استلامه يرتبط المساعد بجوالك ويبدأ بتلقي الأوامر.',
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _generateQr,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.qr_code_2_rounded),
                    label: Text(_busy ? 'جاري الإنشاء…' : 'إنشاء رمز QR للربط'),
                  ),
                ),
              ],
            ),
          )
        else
          SurfaceCard(
            padding: const EdgeInsets.all(20),
            radius: RelayStyle.radiusCard,
            child: Column(
              children: [
                if (_qrPng != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: p.line),
                    ),
                    child: Image.memory(
                      _qrPng!,
                      width: 210,
                      height: 210,
                      fit: BoxFit.contain,
                    ),
                  )
                else
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      color: p.mintSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      Icons.qr_code_2_rounded,
                      size: 110,
                      color: p.emerald,
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  'يتجدد بعد ${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}',
                  style: TextStyle(color: p.emerald, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _sendToWhatsApp,
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('إرسال صورة QR إلى واتساب'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: _blob!));
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تم نسخ رمز الربط'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('نسخ الرمز'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: widget.onDone,
                        child: const Text('دخول للتطبيق'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          SurfaceCard(
            color: _isError ? p.danger.withValues(alpha: 0.1) : p.mintSoft,
            borderColor: _isError
                ? p.danger.withValues(alpha: 0.35)
                : p.emerald.withValues(alpha: 0.35),
            padding: const EdgeInsets.all(14),
            child: Text(
              _message!,
              style: TextStyle(
                color: _isError ? p.danger : p.ink,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
        if (widget.onSkip != null) ...[
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: widget.onSkip,
              child: Text(
                'تخطي الربط الآن (يمكنك الربط لاحقاً من الإعدادات)',
                style: TextStyle(color: p.muted, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: p.mintSoft,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: TextStyle(
                color: p.emerald,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13.5, color: p.ink, height: 1.4),
          ),
        ),
      ],
    );
  }
}
