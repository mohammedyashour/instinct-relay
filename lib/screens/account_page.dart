import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.onBack,
    required this.onOpenAuth,
    required this.onChanged,
  });

  final VoidCallback onBack;
  final ValueChanged<String> onOpenAuth;
  final VoidCallback onChanged;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  Map<String, dynamic> _auth = {};
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final state = await RelayApi.authState();
      if (mounted) {
        setState(() {
          _auth = state;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _linkPhone() async {
    setState(() => _busy = true);
    final res = await RelayApi.accountAction('link');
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
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('رمز ربط المساعد'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'يظهر هذا الرمز مرة واحدة فقط. انسخه وسلّمه لمساعدك Instinct ولا تشاركه مع أي طرف غير موثوق.',
                style: TextStyle(fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 12),
              SelectableText(
                blob,
                style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: blob));
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ رمز الربط')),
                  );
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 17),
              label: const Text('نسخ'),
            ),
          ],
        ),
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
          leading: PressableScale(
            onTap: widget.onBack,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: p.line),
              ),
              child: Icon(Icons.arrow_forward_rounded, color: p.ink, size: 20),
            ),
          ),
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
                  'ربط الجهاز',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _linkPhone,
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('ربط الحساب / إصدار رمز جديد'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: RelayApi.openDeliveryCheck,
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('فحص وصول الأوامر والتطبيق مغلق'),
                ),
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
              ],
            ),
          ),
        ],
      ],
    );
  }
}
