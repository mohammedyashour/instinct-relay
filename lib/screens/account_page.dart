import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/link_token.dart';
import '../services/relay_api.dart';
import 'delete_account_page.dart';
import '../theme/app_theme.dart';
import '../theme/relay_scale.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.onBack,
    required this.onOpenAuth,
    required this.onChanged,
    this.onOpenProfile,
    this.onOpenPair,
    this.onOpenLog,
    this.onOpenBackup,
    this.onOpenLevels,
    this.fennecLevel,
    this.fennecPoints,
  });

  final VoidCallback onBack;
  final ValueChanged<String> onOpenAuth;
  final VoidCallback onChanged;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenPair;

  /// Opens the commands log (سجل الأوامر).
  final VoidCallback? onOpenLog;

  /// Opens the encrypted backup settings.
  final VoidCallback? onOpenBackup;

  /// Opens the Fennec levels page (plaque tap).
  final VoidCallback? onOpenLevels;

  /// Real Fennec level and points for the plaque; plaque hidden when level is null.
  final int? fennecLevel;
  final int? fennecPoints;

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

  // ------------------------------------------------------------ design UI

  static const _linkGreenTop = Color(0xFF0F8F66);
  static const _linkGreenBottom = Color(0xFF0A6B4C);

  BoxDecoration _card(BuildContext context, {double radius = 40}) => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(context.s(radius)),
    boxShadow: const [
      BoxShadow(color: RelayDesign.cardShadow, blurRadius: 14, offset: Offset(0, 4)),
    ],
  );

  Widget _img(String name, double size, IconData fallback, Color color) => Image.asset(
    'assets/images/design/$name.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    errorBuilder: (context, error, stack) => Icon(fallback, size: size * 0.8, color: color),
  );

  Widget _profileCard(BuildContext context, bool signedIn, String email) {
    final name = (_profile['name']?.toString() ?? '').isNotEmpty
        ? _profile['name'].toString()
        : (_auth['displayName']?.toString() ?? '');
    final shownName = name.isNotEmpty ? name : 'حسابي';
    final shownEmail = signedIn && email.isNotEmpty ? email : 'لم تسجل دخول بعد';
    final avatar = context.s(230);
    return Container(
      key: const Key('account_profile_card'),
      padding: EdgeInsets.all(context.s(26)),
      decoration: _card(context),
      child: Row(
        children: [
          SizedBox(
            width: avatar,
            height: avatar,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: _img('fox_account', avatar, Icons.person_rounded, RelayDesign.green),
                ),
                PositionedDirectional(
                  end: context.s(-4),
                  bottom: context.s(4),
                  child: GestureDetector(
                    key: const Key('account_edit_avatar'),
                    onTap: widget.onOpenProfile,
                    child: Container(
                      width: context.s(60),
                      height: context.s(60),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6)],
                      ),
                      child: Icon(Icons.edit_rounded, size: context.s(32), color: RelayDesign.green),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: context.s(22)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        shownName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.s(58),
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: RelayDesign.titleInk,
                        ),
                      ),
                    ),
                    if (widget.onOpenProfile != null)
                      GestureDetector(
                        onTap: widget.onOpenProfile,
                        child: Icon(
                          Icons.chevron_left_rounded,
                          size: context.s(46),
                          color: RelayDesign.bodyInk,
                        ),
                      ),
                  ],
                ),
                Text(
                  shownEmail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.s(28), color: RelayDesign.bodyInk),
                ),
                if (widget.fennecLevel != null) ...[
                  SizedBox(height: context.s(14)),
                  _levelPlaque(context),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _levelPlaque(BuildContext context) {
    final pts = widget.fennecPoints;
    final ptsText = pts == null ? '' : '${_group3(pts)} نقطة';
    return GestureDetector(
      key: const Key('account_level_plaque'),
      onTap: widget.onOpenLevels,
      child: Container(
        height: context.s(124),
        padding: EdgeInsets.symmetric(horizontal: context.s(16)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.s(36)),
          gradient: const LinearGradient(colors: [Color(0xFFFFF3CD), Color(0xFFFFE08A)]),
          border: Border.all(color: const Color(0xFFFFC93C), width: 3),
        ),
        child: Row(
          children: [
            SizedBox(
              width: context.s(76),
              height: context.s(76),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(Icons.star_rounded, size: context.s(92), color: const Color(0xFFFFB02E)),
                  Text(
                    '${widget.fennecLevel}',
                    style: TextStyle(
                      fontSize: context.s(34),
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF7A4A00),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: context.s(14)),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مستوى فينكس',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: context.s(32),
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF5A3600),
                      ),
                    ),
                    if (ptsText.isNotEmpty)
                      Text(
                        ptsText,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: context.s(26),
                          height: 1.25,
                          color: const Color(0xFFB7791F),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _img('crown_coin', context.s(80), Icons.monetization_on_rounded, const Color(0xFFFFB02E)),
          ],
        ),
      ),
    );
  }

  static String _group3(int v) {
    final s = v.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  Widget _pillButton(
    BuildContext context, {
    Key? key,
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    Color color = RelayDesign.greenDark,
    Color border = Colors.transparent,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: context.s(80),
        padding: EdgeInsets.symmetric(horizontal: context.s(16)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(context.s(40)),
          border: Border.all(color: border, width: 3),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: context.s(40)),
            SizedBox(width: context.s(12)),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.s(32),
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linkCard(BuildContext context, bool linked) {
    return Container(
      key: const Key('account_link_card'),
      padding: EdgeInsets.fromLTRB(context.s(26), context.s(22), context.s(26), context.s(22)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.s(40)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_linkGreenTop, _linkGreenBottom],
        ),
        boxShadow: const [
          BoxShadow(color: RelayDesign.cardShadow, blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الربط مع إنستينكت',
                      style: TextStyle(
                        fontSize: context.s(52),
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: context.s(8)),
                    Row(
                      children: [
                        Icon(Icons.lock_rounded, color: const Color(0xFFFFD54F), size: context.s(34)),
                        SizedBox(width: context.s(8)),
                        Flexible(
                          child: Text(
                            'مساعدك يتحكم بجهازك بأمان',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: context.s(24), color: Colors.white),
                          ),
                        ),
                        SizedBox(width: context.s(12)),
                        Container(
                          key: const Key('account_link_status'),
                          padding: EdgeInsets.symmetric(horizontal: context.s(18), vertical: context.s(6)),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(context.s(30)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: context.s(18),
                                height: context.s(18),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: linked ? const Color(0xFF1DB954) : const Color(0xFFB0B8C0),
                                ),
                              ),
                              SizedBox(width: context.s(8)),
                              Text(
                                linked ? 'متصل' : 'غير متصل',
                                style: TextStyle(
                                  fontSize: context.s(26),
                                  fontWeight: FontWeight.w800,
                                  color: RelayDesign.greenDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: context.s(10)),
              _img('acct_link_phone', context.s(190), Icons.phonelink_rounded, Colors.white),
            ],
          ),
          SizedBox(height: context.s(14)),
          if (linked)
            Row(
              children: [
                Expanded(
                  child: _pillButton(
                    context,
                    key: const Key('account_commands_log'),
                    label: 'سجل الأوامر',
                    icon: Icons.format_list_bulleted_rounded,
                    onTap: widget.onOpenLog,
                  ),
                ),
                SizedBox(width: context.s(22)),
                Expanded(
                  child: _pillButton(
                    context,
                    key: const Key('account_unlink'),
                    label: 'قطع الربط',
                    icon: Icons.link_off_rounded,
                    color: const Color(0xFFC62828),
                    border: const Color(0xFFE57373),
                    onTap: _busy
                        ? null
                        : () => _confirmAction(
                            'فصل المساعد',
                            'سيتوقف المساعد عن إرسال الأوامر لهذا الهاتف فوراً.',
                            'revoke',
                          ),
                  ),
                ),
              ],
            )
          else
            _pillButton(
              context,
              key: const Key('account_link_phone'),
              label: 'إصدار QR وإرساله لواتساب إنستينكت',
              icon: Icons.qr_code_2_rounded,
              onTap: _busy ? null : _linkPhone,
            ),
          if (!linked && widget.onOpenPair != null) ...[
            SizedBox(height: context.s(10)),
            _pillButton(
              context,
              key: const Key('account_open_pair'),
              label: 'فتح شاشة الربط الكاملة',
              icon: Icons.qr_code_scanner_rounded,
              onTap: widget.onOpenPair,
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required Key key,
    required String asset,
    required IconData fallback,
    required Color tint,
    required String title,
    required String sub,
    required VoidCallback? onTap,
    bool danger = false,
  }) {
    final tile = context.s(92);
    return GestureDetector(
      key: key,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: context.s(112),
        padding: EdgeInsets.symmetric(horizontal: context.s(22)),
        decoration: _card(context, radius: 36),
        child: Row(
          children: [
            Container(
              width: tile,
              height: tile,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(context.s(28))),
              child: Padding(
                padding: EdgeInsets.all(context.s(10)),
                child: _img(asset, tile, fallback, danger ? const Color(0xFFC62828) : RelayDesign.green),
              ),
            ),
            SizedBox(width: context.s(20)),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: context.s(34),
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      color: danger ? const Color(0xFFB71C1C) : RelayDesign.titleInk,
                    ),
                  ),
                  Text(
                    sub,
                    style: TextStyle(fontSize: context.s(25), height: 1.25, color: RelayDesign.bodyInk),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              size: context.s(46),
              color: danger ? const Color(0xFFE57373) : RelayDesign.bodyInk,
            ),
          ],
        ),
      ),
    );
  }

  Widget _link(BuildContext context, String label, IconData icon, VoidCallback? onTap, {Key? key, Color? color}) {
    final c = color ?? RelayDesign.greenDark;
    return TextButton.icon(
      key: key,
      onPressed: onTap,
      icon: Icon(icon, size: context.s(34), color: c),
      label: Text(
        label,
        style: TextStyle(fontSize: context.s(26), fontWeight: FontWeight.w700, color: c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linked = _auth['linked'] == true;
    final signedIn = _auth['signedIn'] == true;
    final email = _auth['email']?.toString() ?? '';
    final gap = SizedBox(height: context.s(18));

    return ListView(
      padding: EdgeInsets.fromLTRB(context.s(28), context.s(24), context.s(28), context.s(32)),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(context.s(14), 0, context.s(8), context.s(14)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حسابي',
                      style: TextStyle(
                        fontSize: context.s(66),
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: RelayDesign.titleInk,
                      ),
                    ),
                    Text(
                      'إدارة حسابك وتخصيص تجربتك',
                      style: TextStyle(fontSize: context.s(28), color: RelayDesign.bodyInk),
                    ),
                  ],
                ),
              ),
              // Back arrow stays (end side) although the mockup has none.
              GestureDetector(
                key: const Key('account_back'),
                onTap: widget.onBack,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: context.s(76),
                  height: context.s(76),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Icon(Icons.arrow_back_rounded, size: context.s(42), color: RelayDesign.greenDark),
                ),
              ),
            ],
          ),
        ),
        if (_loading)
          Padding(
            padding: EdgeInsets.all(context.s(60)),
            child: const Center(child: CircularProgressIndicator(color: RelayDesign.green)),
          )
        else ...[
          _profileCard(context, signedIn, email),
          gap,
          _linkCard(context, linked),
          gap,
          _row(
            context,
            key: const Key('account_row_profile'),
            asset: 'acct_profile',
            fallback: Icons.person_rounded,
            tint: const Color(0xFFDCEBFF),
            title: 'تعديل الملف الشخصي',
            sub: 'تحديث معلوماتك وصورتك',
            onTap: widget.onOpenProfile,
          ),
          SizedBox(height: context.s(14)),
          _row(
            context,
            key: const Key('account_row_country'),
            asset: 'acct_flag',
            fallback: Icons.flag_rounded,
            tint: const Color(0xFFDDF4E6),
            title: 'الدولة والمدينة',
            sub: (_profile['country']?.toString() ?? '').isNotEmpty
                ? _profile['country'].toString()
                : 'اختر موقعك لتجربة أفضل',
            onTap: widget.onOpenProfile,
          ),
          SizedBox(height: context.s(14)),
          _row(
            context,
            key: const Key('account_row_backup'),
            asset: 'acct_backup',
            fallback: Icons.cloud_done_rounded,
            tint: const Color(0xFFD8EEFB),
            title: 'النسخ الاحتياطي المشفر',
            sub: 'حفظ محادثاتك وبياناتك بأمان',
            onTap: widget.onOpenBackup,
          ),
          SizedBox(height: context.s(14)),
          _row(
            context,
            key: const Key('account_row_delete'),
            asset: 'acct_trash',
            fallback: Icons.delete_rounded,
            tint: const Color(0xFFFFE0E0),
            title: 'حذف الحساب',
            sub: 'حذف جميع بياناتك بشكل نهائي',
            danger: true,
            onTap: _busy ? null : _openDeleteAccount,
          ),
          if (linked) ...[
            SizedBox(height: context.s(14)),
            Container(
              padding: EdgeInsets.symmetric(horizontal: context.s(22), vertical: context.s(6)),
              decoration: _card(context, radius: 36),
              child: SwitchListTile(
                key: const Key('account_mirror_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'عرض محادثة واتساب مع إنستينكت هنا',
                  style: TextStyle(
                    fontSize: context.s(28),
                    fontWeight: FontWeight.w800,
                    color: RelayDesign.titleInk,
                  ),
                ),
                subtitle: Text(
                  'اختياري ومعطّل افتراضياً',
                  style: TextStyle(fontSize: context.s(24), color: RelayDesign.bodyInk),
                ),
                value: _mirror,
                onChanged: _toggleMirror,
              ),
            ),
          ],
          SizedBox(height: context.s(14)),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              _link(
                context,
                signedIn ? 'تبديل الحساب' : 'تسجيل الدخول',
                Icons.login_rounded,
                () => widget.onOpenAuth('bind'),
                key: const Key('account_sign_in'),
              ),
              _link(
                context,
                'استرجاع حسابي على هذا الجوال',
                Icons.phonelink_setup_rounded,
                () => widget.onOpenAuth('recover'),
                key: const Key('account_recover'),
              ),
              if (signedIn)
                _link(
                  context,
                  'تسجيل الخروج',
                  Icons.logout_rounded,
                  _busy
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final res = await RelayApi.authSignOut();
                          if (!mounted) return;
                          messenger.showSnackBar(
                            SnackBar(content: Text(res['message']?.toString() ?? 'تم تسجيل الخروج')),
                          );
                          await _load();
                          widget.onChanged();
                        },
                  key: const Key('account_sign_out'),
                ),
              if (!linked)
                _link(
                  context,
                  'فحص وصول الأوامر والتطبيق مغلق',
                  Icons.verified_outlined,
                  RelayApi.openDeliveryCheck,
                  key: const Key('account_delivery_check'),
                ),
              _link(
                context,
                'حذف كل بياناتي من الخادم',
                Icons.delete_forever_outlined,
                _busy
                    ? null
                    : () => _confirmAction(
                        'حذف البيانات من الخادم',
                        'سيتم حذف جميع الأجهزة المرتبطة والأوامر والذاكرة من الخادم بشكل نهائي.',
                        'delete',
                      ),
                key: const Key('account_delete_server'),
                color: const Color(0xFFB71C1C),
              ),
            ],
          ),
        ],
      ],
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
