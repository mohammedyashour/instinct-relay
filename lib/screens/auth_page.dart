import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

enum AuthViewMode { signIn, signUp, recover }

class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.onChanged,
    this.onBack,
    this.onAuthenticated,
    this.initialMode = AuthViewMode.signIn,
  });

  final VoidCallback onChanged;
  final VoidCallback? onBack;
  final ValueChanged<Map<String, dynamic>>? onAuthenticated;
  final AuthViewMode initialMode;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  late AuthViewMode _mode;
  bool _obscure = true;
  bool _busy = false;
  bool _needsVerify = false;
  bool _isError = false;
  String _statusText = '';
  Map<String, dynamic> _auth = {};

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final state = await RelayApi.authState();
      if (!mounted) return;
      setState(() {
        _auth = state;
        if (state['signedIn'] == true &&
            (state['email']?.toString() ?? '').isNotEmpty &&
            _statusText.isEmpty) {
          _statusText = 'مسجّل دخول: ${state['email']}';
          _isError = false;
        }
      });
    } catch (_) {}
  }

  String get _bindMode => _mode == AuthViewMode.recover ? 'recover' : 'bind';

  void _switchMode(AuthViewMode next) {
    setState(() {
      _mode = next;
      _statusText = '';
      _isError = false;
      _needsVerify = false;
    });
  }

  Future<void> _handleResult(Map<String, dynamic> res) async {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _auth = res;
      _needsVerify = res['needsVerify'] == true;
      _statusText = res['message']?.toString() ?? '';
      _isError = res['ok'] != true && !_needsVerify;
    });
    if (res['ok'] == true) {
      widget.onChanged();
      widget.onAuthenticated?.call(res);
    }
  }

  Future<void> _googleSignIn() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _isError = false;
      _statusText = 'جاري الاتصال بحساب Google…';
    });
    final res = await RelayApi.authSignInGoogle(mode: _bindMode);
    await _handleResult(res);
  }

  Future<void> _submitEmail() async {
    final mail = _email.text.trim();
    final pass = _password.text;
    if (!mail.contains('@') || pass.length < 6) {
      setState(() {
        _isError = true;
        _statusText = 'أدخل بريداً صحيحاً وكلمة مرور من 6 أحرف على الأقل.';
      });
      return;
    }
    if (_mode == AuthViewMode.signUp && pass != _confirmPassword.text) {
      setState(() {
        _isError = true;
        _statusText = 'كلمتا السر غير متطابقتين.';
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _isError = false;
      _statusText = _mode == AuthViewMode.signUp
          ? 'جاري إنشاء الحساب…'
          : 'جاري تسجيل الدخول…';
    });
    final res = _mode == AuthViewMode.signUp
        ? await RelayApi.authSignUpEmail(mail, pass)
        : await RelayApi.authSignInEmail(mail, pass, mode: _bindMode);
    await _handleResult(res);
  }

  Future<void> _verifyAndContinue() async {
    setState(() {
      _busy = true;
      _isError = false;
      _statusText = 'جاري التحقق من تفعيل البريد…';
    });
    final res = await RelayApi.authVerifyAndBind(mode: _bindMode);
    await _handleResult(res);
  }

  Future<void> _resetPassword() async {
    final mail = _email.text.trim();
    if (!mail.contains('@')) {
      setState(() {
        _isError = true;
        _statusText = 'أدخل بريدك الإلكتروني أولاً لإرسال رابط الاستعادة.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _isError = false;
      _statusText = 'جاري إرسال رابط استعادة كلمة السر…';
    });
    final res = await RelayApi.authResetPassword(mail);
    await _handleResult(res);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final firebaseReady = _auth['firebaseReady'] != false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Row(
          children: [
            if (widget.onBack != null)
              PressableScale(
                onTap: widget.onBack,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: p.line),
                  ),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: p.ink,
                    size: 20,
                  ),
                ),
              ),
            const Spacer(),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                'INSTINCT / RELAY',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: p.emerald,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 128, 18),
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
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      '✦ أهلاً بك في Instinct',
                      style: TextStyle(
                        color: Color(0xFF9DF5C6),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    switch (_mode) {
                      AuthViewMode.signIn => 'تسجيل الدخول',
                      AuthViewMode.signUp => 'إنشاء حساب جديد',
                      AuthViewMode.recover => 'استرجاع حسابي',
                    },
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    switch (_mode) {
                      AuthViewMode.signIn =>
                        'سجّل دخولك للوصول إلى عاداتك وتذكيراتك ومساعدك الشخصي فَنَك.',
                      AuthViewMode.signUp =>
                        'أنشئ حسابك ثم أكمل بياناتك الشخصية لتخصيص تجربتك.',
                      AuthViewMode.recover =>
                        'سجّل دخول بنفس الحساب لنقل الربط إلى هذا الجهاز.',
                    },
                    style: const TextStyle(
                      color: Color(0xFFD5EFE3),
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            PositionedDirectional(
              end: 6,
              bottom: 0,
              top: -20,
              child: IgnorePointer(
                child: Image.asset(
                  'assets/images/fanak_hero.png',
                  width: 118,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          padding: const EdgeInsets.all(5),
          radius: 18,
          child: Row(
            children: [
              _ModeTab(
                label: 'تسجيل الدخول',
                selected: _mode == AuthViewMode.signIn,
                onTap: () => _switchMode(AuthViewMode.signIn),
              ),
              _ModeTab(
                label: 'إنشاء حساب',
                selected: _mode == AuthViewMode.signUp,
                onTap: () => _switchMode(AuthViewMode.signUp),
              ),
              _ModeTab(
                label: 'استرجاع',
                selected: _mode == AuthViewMode.recover,
                onTap: () => _switchMode(AuthViewMode.recover),
              ),
            ],
          ),
        ),
        if (_needsVerify) ...[
          const SizedBox(height: 14),
          _ActivationNotice(
            email: _email.text.trim(),
            message: _statusText,
            busy: _busy,
            onContinue: _verifyAndContinue,
          ),
        ],
        const SizedBox(height: 14),
        if (!firebaseReady)
          SurfaceCard(
            color: p.amberSoft,
            borderColor: p.amber.withValues(alpha: 0.4),
            child: Text(
              'تسجيل الدخول عبر Firebase غير مفعّل في هذه النسخة (تأكد من إعدادات fcm.json).',
              style: TextStyle(
                color: p.ink,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          )
        else
          SurfaceCard(
            padding: const EdgeInsets.all(18),
            radius: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_mode != AuthViewMode.recover) ...[
                  PressableScale(
                    onTap: () {
                      if (!_busy) _googleSignIn();
                    },
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: p.canvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.line, width: 1.2),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: p.isDark
                                  ? const Color(0xFF1D2D44)
                                  : const Color(0xFFEEF3FE),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Text(
                                'G',
                                style: TextStyle(
                                  color: Color(0xFF4285F4),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _mode == AuthViewMode.signUp
                                ? 'التسجيل بحساب Google'
                                : 'الدخول بحساب Google',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: Divider(color: p.line)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'أو بالبريد الإلكتروني',
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ),
                      Expanded(child: Divider(color: p.line)),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    hintText: 'name@example.com',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: _obscure,
                  textDirection: TextDirection.ltr,
                  onSubmitted: (_) {
                    if (_mode != AuthViewMode.signUp) _submitEmail();
                  },
                  decoration: InputDecoration(
                    labelText: 'كلمة السر',
                    hintText: '6 أحرف على الأقل',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                if (_mode == AuthViewMode.signUp) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmPassword,
                    obscureText: _obscure,
                    textDirection: TextDirection.ltr,
                    onSubmitted: (_) => _submitEmail(),
                    decoration: const InputDecoration(
                      labelText: 'تأكيد كلمة السر',
                      hintText: 'أعد كتابة كلمة السر',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (_mode == AuthViewMode.signIn)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: _busy ? null : _resetPassword,
                      child: const Text('نسيت كلمة السر؟'),
                    ),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: _busy ? null : _submitEmail,
                    child: _busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            switch (_mode) {
                              AuthViewMode.signIn => 'تسجيل الدخول',
                              AuthViewMode.signUp => 'إنشاء الحساب',
                              AuthViewMode.recover => 'استرجاع الحساب',
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => _switchMode(
                            _mode == AuthViewMode.signUp
                                ? AuthViewMode.signIn
                                : AuthViewMode.signUp,
                          ),
                    child: Text(
                      _mode == AuthViewMode.signUp
                          ? 'لديك حساب بالفعل؟ سجّل الدخول'
                          : 'ليس لديك حساب؟ أنشئ حساباً جديداً',
                      style: TextStyle(
                        color: p.emerald,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_statusText.isNotEmpty && !_needsVerify) ...[
          const SizedBox(height: 14),
          SurfaceCard(
            color: _isError
                ? p.danger.withValues(alpha: 0.1)
                : p.mintSoft,
            borderColor: _isError
                ? p.danger.withValues(alpha: 0.35)
                : p.emerald.withValues(alpha: 0.35),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  _isError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  color: _isError ? p.danger : p.emerald,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _statusText,
                    style: TextStyle(
                      color: _isError ? p.danger : p.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: RelayMotion.fast,
          curve: RelayMotion.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.emerald : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected
                    ? (p.isDark ? const Color(0xFF06251C) : Colors.white)
                    : p.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Big, hard-to-miss notice shown after sign-up until the e-mail is activated.
class _ActivationNotice extends StatelessWidget {
  const _ActivationNotice({
    required this.email,
    required this.message,
    required this.busy,
    required this.onContinue,
  });

  final String email;
  final String message;
  final bool busy;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        color: p.amberSoft,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.amber, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: p.amber.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.mark_email_unread_rounded, size: 42, color: p.amber),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'فعّل بريدك الإلكتروني الآن',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p.ink),
          ),
          const SizedBox(height: 8),
          Text(
            email.isEmpty
                ? 'أرسلنا لك رسالة تفعيل. افتح بريدك واضغط على رابط التفعيل، ثم ارجع هنا.'
                : 'أرسلنا رسالة تفعيل إلى $email. افتح بريدك واضغط على رابط التفعيل، ثم ارجع هنا.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, height: 1.5, color: p.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'إذا لم تجدها، تفقّد مجلد الرسائل غير المرغوبة (Spam).',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: p.muted),
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: p.muted),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: busy ? null : onContinue,
              icon: const Icon(Icons.mark_email_read_outlined),
              label: const Text('فعّلت الإيميل، متابعة', style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}
