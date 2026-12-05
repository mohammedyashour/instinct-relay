import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/link_token.dart';
import '../services/relay_api.dart';
import 'delete_account_page.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.onBack,
    required this.onOpenAuth,
    required this.onChanged,
    this.onOpenProfile,
    this.onOpenPair,
  });

  final VoidCallback onBack;
  final ValueChanged<String> onOpenAuth;
  final VoidCallback onChanged;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenPair;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  Map<String, dynamic> _auth = {};
  Map<String, dynamic> _profile = {};
  bool _loading = true;
  bool _busy = false;
  bool _mirror = false;

  @override
  void initState() {
    super.initState();
    _load();
    RelayApi.getMirror()
        .then((v) {
          if (mounted) setState(() => _mirror = v);
        })
        .catchError((_) {});
  }

  /// Explicit consent: off by default; turning it on lets Instinct send the WhatsApp conversation to this phone.
  Future<void> _toggleMirror(bool want) async {
    if (want) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('عرض محادثة واتساب هنا؟'),
          content: const Text(
            'إذا وافقت، سيرسل إنستينكت رسائل محادثتك معه على واتساب (رسائلك وردوده) إلى هذا الهاتف '
            'مشفّرة، لتظهر في محادثة التطبيق وتُحفظ على جهازك فقط. يمكنك إيقافها في أي وقت.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لا'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('أوافق'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await RelayApi.setMirror(want);
    if (mounted) setState(() => _mirror = want);
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        RelayApi.authState(),
        RelayApi.getProfile(),
      ]);
      if (mounted) {
        setState(() {
          _auth = results[0];
          _profile = results[1];
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _linkPhone() async {
    setState(() => _busy = true);
    final res = await LinkToken.issue('account_link_phone');
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['accountRequired'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('سجّل دخولك أولاً لإصدار رمز الربط.')),
      );
      widget.onOpenAuth('bind');
      return;
    }
    if (res['ok'] == true && (res['blob']?.toString() ?? '').isNotEmpty) {
      final blob = res['blob'].toString();
      final rawPng = res['qrPng'];
      Uint8List? qrBytes;
      if (rawPng is Uint8List) {
        qrBytes = rawPng;
      } else if (rawPng is List) {
        qrBytes = Uint8List.fromList(rawPng.cast<int>());
      }
      await showDialog<void>(
        context: context,
        builder: (ctx) => _PairQrDialog(blob: blob, qrBytes: qrBytes),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message']?.toString() ?? 'تعذّر الربط')),
      );
    }
    await _load();
    widget.onChanged();
  }

  Future<void> _confirmAction(
    String title,
    String body,
    String action,
  ) async {
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    final res = await RelayApi.accountAction(action);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res['message']?.toString() ?? 'تم')),
    );
    await _load();
    widget.onChanged();
  }

  void _openDeleteAccount() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeleteAccountPage(
          onDeleted: () {
            Navigator.of(context).pop();
            widget.onChanged();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final linked = _auth['linked'] == true;
    final signedIn = _auth['signedIn'] == true;
    final email = _auth['email']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        PageHeader(
          title: 'حسابي والربط',
          subtitle: 'إدارة حسابك وتوصيل المساعد بالجهاز',
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 14),
          leading: RoundBackButton(onTap: widget.onBack),
        ),
        if (_loading)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: p.emerald)),
          )
        else ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [p.heroStart, p.heroMid, p.heroEnd],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        signedIn && email.isNotEmpty
                            ? email
                            : 'لم تسجل دخول بعد',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      StatusPill(
                        dot: true,
                        label: linked ? 'الجهاز مربوط' : 'الجهاز غير مربوط',
                        color: linked
                            ? const Color(0xFF9DF5C6)
                            : const Color(0xFFFFC5B8),
                        background: Colors.white.withValues(alpha: 0.12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'البيانات الشخصية',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 10),
                _ProfileInfoLine(
                  label: 'الاسم',
                  value: (_profile['name']?.toString() ?? '').isNotEmpty
                      ? _profile['name'].toString()
                      : (_auth['displayName']?.toString() ?? 'غير محدد'),
                ),
                _ProfileInfoLine(
                  label: 'الدولة',
                  value: (_profile['country']?.toString() ?? '').isNotEmpty
                      ? _profile['country'].toString()
                      : 'غير محددة',
                ),
                _ProfileInfoLine(
                  label: 'تاريخ الميلاد',
                  value: (_profile['birthDate']?.toString() ?? '').isNotEmpty
                      ? _profile['birthDate'].toString()
                      : 'غير محدد',
                ),
                _ProfileInfoLine(
                  label: 'الديانة',
                  value: _profile['religion']?.toString() == 'christian'
                      ? 'مسيحي'
                      : 'مسلم',
                ),
                if (widget.onOpenProfile != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: widget.onOpenProfile,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('تعديل البيانات الشخصية والديانة'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ربط الجهاز',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 12),
                if (linked)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('عرض محادثة واتساب مع إنستينكت هنا'),
                    subtitle: const Text('اختياري ومعطّل افتراضياً'),
                    value: _mirror,
                    onChanged: _toggleMirror,
                  ),
                if (linked)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _confirmAction(
                            'فصل المساعد',
                            'سيتوقف المساعد عن إرسال الأوامر لهذا الهاتف فوراً.',
                            'revoke',
                          ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.danger,
                      side: BorderSide(color: p.danger.withValues(alpha: 0.4)),
                    ),
                    icon: const Icon(Icons.link_off_rounded),
                    label: const Text('فصل المساعد'),
                  )
                else ...[
                  FilledButton.icon(
                    onPressed: _busy ? null : _linkPhone,
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text('إصدار QR وإرساله لواتساب إنستينكت'),
                  ),
                  if (widget.onOpenPair != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: widget.onOpenPair,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('فتح شاشة الربط الكاملة'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: RelayApi.openDeliveryCheck,
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('فحص وصول الأوامر والتطبيق مغلق'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'الحساب',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => widget.onOpenAuth('bind'),
                  icon: const Icon(Icons.login_rounded),
                  label: Text(
                    signedIn ? 'تبديل الحساب / تسجيل الدخول' : 'تسجيل الدخول',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => widget.onOpenAuth('recover'),
                  icon: const Icon(Icons.phonelink_setup_rounded),
                  label: const Text('استرجاع حسابي على هذا الجوال'),
                ),
                if (signedIn) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final res = await RelayApi.authSignOut();
                            if (!mounted) return;
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  res['message']?.toString() ??
                                      'تم تسجيل الخروج',
                                ),
                              ),
                            );
                            await _load();
                            widget.onChanged();
                          },
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('تسجيل الخروج'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            borderColor: p.danger.withValues(alpha: 0.3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'منطقة الخطر',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: p.danger,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _confirmAction(
                          'فصل المساعد',
                          'سيتوقف المساعد عن إرسال الأوامر لهذا الهاتف فوراً.',
                          'revoke',
                        ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.danger,
                    side: BorderSide(color: p.danger.withValues(alpha: 0.4)),
                  ),
                  icon: const Icon(Icons.link_off_rounded),
                  label: const Text('فصل المساعد'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _confirmAction(
                          'حذف البيانات من الخادم',
                          'سيتم حذف جميع الأجهزة المرتبطة والأوامر والذاكرة من الخادم بشكل نهائي.',
                          'delete',
                        ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.danger,
                    side: BorderSide(color: p.danger.withValues(alpha: 0.4)),
                  ),
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('حذف كل بياناتي من الخادم'),
                ),
                const SizedBox(height: 14),
                Divider(color: p.line),
                const SizedBox(height: 8),
                Text(
                  'حذف الحساب يمحو ملفك وسجلاتك وربطك نهائياً من التطبيق والخادم، ولا رجوع عنه.',
                  style: TextStyle(color: p.muted, fontSize: 12, height: 1.5),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _openDeleteAccount,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.danger,
                    side: BorderSide(color: p.danger, width: 1.2),
                  ),
                  icon: const Icon(Icons.no_accounts_outlined),
                  label: const Text('حذف حسابي نهائياً'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ProfileInfoLine extends StatelessWidget {
  const _ProfileInfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              color: p.muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: p.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// QR link dialog. The code is issued once when the dialog opens and is never
/// re-issued from here; the dialog watches the live link state and closes
/// itself as soon as the link is confirmed.
class _PairQrDialog extends StatefulWidget {
  const _PairQrDialog({required this.blob, required this.qrBytes});

  final String blob;
  final Uint8List? qrBytes;

  @override
  State<_PairQrDialog> createState() => _PairQrDialogState();
}

class _PairQrDialogState extends State<_PairQrDialog> {
  Timer? _watch;
  bool _linked = false;

  @override
  void initState() {
    super.initState();
    _watch = Timer.periodic(const Duration(seconds: 3), (_) async {
      final st = await RelayApi.linkState().catchError((_) => 'unknown');
      if (!mounted || _linked) return;
      if (st == 'linked') {
        setState(() => _linked = true);
        _watch?.cancel();
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (mounted) Navigator.of(context).pop();
      }
    });
  }

  @override
  void dispose() {
    _watch?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('رمز QR لربط إنستينكت'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'أرسل صورة رمز QR إلى محادثة إنستينكت على واتساب ليتم الربط ويستطيع تنفيذ أوامرك.',
              style: TextStyle(fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 14),
            if (widget.qrBytes != null)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Image.memory(
                    widget.qrBytes!,
                    width: 190,
                    height: 190,
                    fit: BoxFit.contain,
                  ),
                ),
              )
            else
              SelectableText(
                widget.blob,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontFamily: 'monospace',
                ),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_linked) ...[
                  const Icon(Icons.check_circle_rounded, color: Color(0xFF0E8F68), size: 18),
                  const SizedBox(width: 6),
                  const Text('تم الربط مع إنستينكت', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ] else ...[
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  const Text('بانتظار استلام إنستينكت للرمز…', style: TextStyle(fontSize: 12.5)),
                ],
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _linked
                  ? null
                  : () async {
                      final ok = await RelayApi.sharePairQrWhatsApp(widget.blob);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'تعذّر فتح واتساب مباشرة، انسخ الرمز يدوياً.',
                            ),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.send_rounded),
              label: const Text('إرسال QR إلى واتساب'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إغلاق'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: widget.blob));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم نسخ رمز الربط')),
              );
              Navigator.pop(context);
            }
          },
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('نسخ'),
        ),
      ],
    );
  }
}
