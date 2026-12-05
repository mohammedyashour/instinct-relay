import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Full account deletion: typed confirm, optional re-auth, staged progress,
/// per-stage errors with retry. Native does the real work through
/// deleteAccountFully(keepModels) and needsReauth() on the app channel;
/// stages are idempotent so retry is always safe.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key, required this.onDeleted});

  final VoidCallback onDeleted;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

enum _Phase { confirm, reauth, progress, done }

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  static const _channel = MethodChannel('com.instinct.relay/app');
  static const _confirmWord = 'حذف';
  // FirebaseUser.delete() needs a sign-in newer than about 5 minutes.
  static const _reauthAfterSec = 240;

  static const _stages = [
    ('reauth', 'إعادة التحقق من الدخول'),
    ('firestore', 'الملف الشخصي السحابي'),
    ('server', 'الربط مع الخادم'),
    ('auth', 'الحساب'),
    ('local', 'بيانات هذا الجوال'),
  ];

  final _confirmCtl = TextEditingController();
  final _passwordCtl = TextEditingController();

  _Phase _phase = _Phase.confirm;
  bool _keepModels = false;
  bool _busy = false;

  String _provider = 'google';
  bool _reauthBusy = false;
  String? _reauthError;

  String? _failStage;
  String? _failError;

  bool get _typedOk => _confirmCtl.text.trim() == _confirmWord;

  @override
  void dispose() {
    _confirmCtl.dispose();
    _passwordCtl.dispose();
    super.dispose();
  }

  int _stageIndex(String? key) {
    final i = _stages.indexWhere((s) => s.$1 == key);
    return i < 0 ? 0 : i;
  }

  Future<void> _proceedFromConfirm() async {
    if (!_typedOk || _busy) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    var provider = 'google';
    var needed = false;
    try {
      final r = await _channel.invokeMethod<Object?>('needsReauth');
      final m = (r as Map?)?.cast<String, dynamic>() ?? const {};
      provider = m['provider']?.toString() ?? 'google';
      needed = m['needed'] == true ||
          ((m['ageSeconds'] as num?)?.toInt() ?? 0) > _reauthAfterSec;
    } catch (_) {
      needed = false;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _provider = provider == 'password' ? 'password' : 'google';
    });
    if (needed) {
      setState(() {
        _phase = _Phase.reauth;
        _reauthError = null;
      });
    } else {
      await _startDeletion();
    }
  }

  Future<void> _reauthGoogle() async {
    if (_reauthBusy) return;
    setState(() {
      _reauthBusy = true;
      _reauthError = null;
    });
    try {
      final res = await RelayApi.authSignInGoogle(mode: 'reauth');
      if (!mounted) return;
      if (res['ok'] == true || res['signedIn'] == true) {
        setState(() => _reauthBusy = false);
        await _startDeletion();
      } else {
        setState(() {
          _reauthBusy = false;
          _reauthError =
              res['message']?.toString() ?? 'تعذر تسجيل الدخول، حاول مرة أخرى.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _reauthBusy = false;
          _reauthError = 'تعذر تسجيل الدخول، حاول مرة أخرى.';
        });
      }
    }
  }

  Future<void> _reauthPassword() async {
    if (_reauthBusy) return;
    if (_passwordCtl.text.isEmpty) {
      setState(() => _reauthError = 'اكتب كلمة المرور أولاً.');
      return;
    }
    setState(() {
      _reauthBusy = true;
      _reauthError = null;
    });
    try {
      final auth = await RelayApi.authState();
      final email = auth['email']?.toString() ?? '';
      if (email.isEmpty) {
        setState(() {
          _reauthBusy = false;
          _reauthError = 'تعذر معرفة البريد، سجّل دخولك من صفحة الحساب أولاً.';
        });
        return;
      }
      final res = await RelayApi.authSignInEmail(email, _passwordCtl.text, mode: 'reauth');
      if (!mounted) return;
      if (res['ok'] == true || res['signedIn'] == true) {
        setState(() => _reauthBusy = false);
        await _startDeletion();
      } else {
        setState(() {
          _reauthBusy = false;
          _reauthError =
              res['message']?.toString() ?? 'كلمة المرور غير صحيحة، حاول مرة أخرى.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _reauthBusy = false;
          _reauthError = 'تعذر التحقق، حاول مرة أخرى.';
        });
      }
    }
  }

  Future<void> _startDeletion() async {
    setState(() {
      _phase = _Phase.progress;
      _failStage = null;
      _failError = null;
      _reauthBusy = false;
    });
    Map<String, dynamic> m;
    try {
      final r = await _channel.invokeMethod<Object?>('deleteAccountFully', {
        'keepModels': _keepModels,
      });
      m = (r as Map?)?.cast<String, dynamic>() ?? const {};
    } on PlatformException catch (e) {
      m = {'ok': false, 'stage': 'local', 'error': e.message ?? 'خطأ غير متوقع'};
    } on MissingPluginException {
      m = {'ok': false, 'stage': 'local', 'error': 'غير متاح في هذا البناء'};
    }
    if (!mounted) return;
    if (m['ok'] == true) {
      setState(() => _phase = _Phase.done);
      return;
    }
    final stage = m['stage']?.toString() ?? 'local';
    if (stage == 'reauth') {
      setState(() {
        _phase = _Phase.reauth;
        _reauthBusy = false;
        _reauthError =
            m['error']?.toString() ?? 'فشل التحقق من الدخول، حاول مرة أخرى.';
      });
      return;
    }
    setState(() {
      _failStage = stage;
      _failError = m['error']?.toString() ?? 'خطأ غير معروف';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: switch (_phase) {
          _Phase.confirm => _buildConfirm(p),
          _Phase.reauth => _buildReauth(p),
          _Phase.progress => _buildProgress(p),
          _Phase.done => _buildDone(p),
        },
      ),
    );
  }

  Widget _buildConfirm(RelayPalette p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        PageHeader(
          title: 'حذف الحساب نهائياً',
          subtitle: 'إجراء نهائي لا يمكن التراجع عنه',
          leading: RoundBackButton(onTap: () => Navigator.of(context).pop()),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.danger.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.danger.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, color: p.danger),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'سيُحذف حسابك وبياناتك نهائياً. لا يمكن استرجاع أي منها بعد الإتمام.',
                  style: TextStyle(color: p.ink, fontSize: 13, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ما الذي سيُحذف', style: _t(p, 14.5, FontWeight.w800)),
              const SizedBox(height: 8),
              for (final line in const [
                'ملفك الشخصي (الاسم والدولة وتاريخ الميلاد والديانة والاهتمامات)',
                'سجل الخطوات كاملاً',
                'الربط مع إنستينكت وبيانات الخادم',
                'المحادثات والتذكيرات والمنبهات',
                'البيانات المحلية على هذا الجوال (الإعدادات والذاكرة وسجل الطعام)',
              ])
                _bullet(p, line, p.danger, Icons.remove_circle_outline_rounded),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ما الذي لن يُحذف', style: _t(p, 14.5, FontWeight.w800)),
              const SizedBox(height: 8),
              for (final line in const [
                'ما استلمته إنستينكت أو واتساب سابقاً — اطلب من إنستينكت حذفه بشكل منفصل',
                'النماذج المنزّلة على جوالك إذا فعّلت الاحتفاظ بها',
              ])
                _bullet(p, line, p.muted, Icons.info_outline_rounded),
              const SizedBox(height: 6),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _keepModels,
                onChanged: (v) => setState(() => _keepModels = v ?? false),
                title: Text(
                  'الاحتفاظ بالنماذج المنزّلة على الجهاز',
                  style: _t(p, 13.5, FontWeight.w700),
                ),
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
              Text('للتأكيد، اكتب كلمة «حذف»', style: _t(p, 14, FontWeight.w800)),
              const SizedBox(height: 8),
              TextField(
                controller: _confirmCtl,
                onChanged: (_) => setState(() {}),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(hintText: 'حذف'),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text('إلغاء والرجوع'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _typedOk && !_busy ? _proceedFromConfirm : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.danger,
                  side: BorderSide(color: p.danger, width: 1.2),
                ),
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_forever_outlined, size: 18),
                label: Text(_busy ? 'جاري التحقق…' : 'حذف حسابي نهائياً'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReauth(RelayPalette p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        PageHeader(
          title: 'إعادة التحقق من الدخول',
          subtitle: 'حذف الحساب يتطلب دخولاً حديثاً',
          leading: RoundBackButton(
            onTap: () => setState(() => _phase = _Phase.confirm),
          ),
        ),
        SurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'مرّ وقت على تسجيل دخولك. أعد التحقق لمرة واحدة ثم يبدأ الحذف مباشرة.',
                style: TextStyle(color: p.muted, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 14),
              if (_provider == 'password') ...[
                TextField(
                  controller: _passwordCtl,
                  obscureText: true,
                  onChanged: (_) => setState(() => _reauthError = null),
                  decoration: const InputDecoration(hintText: 'كلمة المرور'),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _reauthBusy ? null : _reauthPassword,
                  icon: _reauthBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.lock_outline_rounded, size: 18),
                  label: Text(_reauthBusy ? 'جاري التحقق…' : 'تأكيد وبدء الحذف'),
                ),
              ] else
                FilledButton.icon(
                  onPressed: _reauthBusy ? null : _reauthGoogle,
                  icon: _reauthBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.g_mobiledata_rounded, size: 22),
                  label: Text(_reauthBusy ? 'جاري تسجيل الدخول…' : 'إعادة الدخول عبر Google'),
                ),
              if (_reauthError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _reauthError!,
                  style: TextStyle(color: p.danger, fontSize: 12.5, height: 1.4),
                ),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => setState(() => _phase = _Phase.confirm),
                child: const Text('رجوع'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProgress(RelayPalette p) {
    final failIndex = _failStage == null ? -1 : _stageIndex(_failStage);
    final runningIndex = _failStage == null ? 0 : failIndex;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        PageHeader(
          title: 'جاري حذف الحساب',
          subtitle: 'لا تسكّر التطبيق حتى يكتمل',
        ),
        SurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (var i = 0; i < _stages.length; i++) ...[
                _stageRow(p, i, failIndex, runningIndex),
                if (i < _stages.length - 1) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        if (_failStage != null) ...[
          const SizedBox(height: 12),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            borderColor: p.danger.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _failStage == 'server'
                      ? 'تعذر الوصول إلى الخادم. حسابك لم يُحذف ولم تُفقد بياناتك — جرّب مرة أخرى.'
                      : _failStage == 'auth'
                          ? 'بيانات الخادم حُذفت، وتبقّى إغلاق الحساب على هذا الجهاز فقط. جرّب مرة أخرى.'
                          : 'توقف الحذف عند مرحلة: ${_stages[failIndex].$2}. لم يُخفَ أي خطأ — جرّب مرة أخرى.',
                  style: TextStyle(color: p.ink, fontSize: 13, height: 1.5),
                ),
                if ((_failError ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _failError!,
                    style: TextStyle(color: p.danger, fontSize: 12, height: 1.4),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _startDeletion,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('إعادة المحاولة'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('إلغاء والخروج'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _stageRow(RelayPalette p, int i, int failIndex, int runningIndex) {
    final Widget icon;
    final Color color;
    if (failIndex >= 0 && i == failIndex) {
      icon = Icon(Icons.error_outline_rounded, color: p.danger, size: 22);
      color = p.danger;
    } else if ((failIndex >= 0 && i < failIndex) || i < runningIndex) {
      icon = Icon(Icons.check_circle_rounded, color: p.emerald, size: 22);
      color = p.emerald;
    } else if (failIndex < 0 && i == runningIndex) {
      icon = SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: p.emerald),
      );
      color = p.emerald;
    } else {
      icon = Icon(Icons.radio_button_off_rounded, color: p.muted, size: 22);
      color = p.muted;
    }
    return Row(
      children: [
        icon,
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _stages[i].$2,
            style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildDone(RelayPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SurfaceCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.check_circle_rounded, color: p.emerald, size: 52),
              const SizedBox(height: 12),
              Text(
                'تم حذف حسابك',
                textAlign: TextAlign.center,
                style: _t(p, 18, FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'حُذفت بياناتك من التطبيق والخادم. ما وصل إنستينكت أو واتساب سابقاً لا يمكن حذفه من هنا — اطلب من إنستينكت حذفه بشكل منفصل.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.6),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: widget.onDeleted,
                child: const Text('العودة للبداية'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _t(RelayPalette p, double size, FontWeight w) =>
      TextStyle(color: p.ink, fontSize: size, fontWeight: w);

  Widget _bullet(RelayPalette p, String text, Color color, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.5)),
          ),
        ],
      ),
    );
  }
}
