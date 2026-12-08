import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_style.dart';
import '../theme/app_theme.dart';
import '../theme/relay_scale.dart';
import '../services/safe_call.dart';
import '../widgets/app_poller.dart';
import '../widgets/ui_kit.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.onChanged,
    this.onBack,
    this.onOpenPhoenix,
    this.points = 0,
    this.serviceEnabled = false,
  });

  final VoidCallback onChanged;
  final VoidCallback? onBack;
  final VoidCallback? onOpenPhoenix;
  final int points;
  final bool serviceEnabled;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

enum ChatMode { instinct, offline, online }

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  List<Map<String, dynamic>> _items = [];
  AppPoller? _poller;
  bool _sending = false;
  bool _initialLoad = true;
  ChatMode _mode = ChatMode.instinct;
  // Online answers live only in this session (not saved to the Instinct chat).
  final List<Map<String, dynamic>> _online = [];
  Map<String, dynamic>? _replyTo;
  bool _mirror = false;

  static const _suggestions = [
    'ذكرني بعد ساعة أشرب مي',
    'أعطني ملخص عاداتي اليوم',
    'ما هي مواقيت الصلاة اليوم؟',
  ];

  @override
  void initState() {
    super.initState();
    _load();
    safeCall(RelayApi.getMirror, false).then((v) {
      if (mounted) setState(() => _mirror = v);
    });
    _poller = AppPoller(const Duration(seconds: 8), _load);
  }

  Future<void> _load() async {
    final items = await safeCall(
      () => RelayApi.collection('chat'),
      List<Map<String, dynamic>>.from(_items),
    );
    if (!mounted) return;
    final hadNew = items.length != _items.length;
    final nearBottom = !_scroll.hasClients ||
        _scroll.position.maxScrollExtent - _scroll.offset < 120;
    setState(() => _items = items);
    if (_initialLoad || (hadNew && nearBottom)) {
      _initialLoad = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: RelayMotion.fast,
            curve: RelayMotion.easeOut,
          );
        }
      });
    }
  }

  Future<void> _send([String? preset]) async {
    var text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _sending || _mode == ChatMode.offline) return;
    if (_replyTo != null) {
      final q = (_replyTo!['text']?.toString() ?? '').replaceAll('\n', ' ');
      final short = q.length > 80 ? '${q.substring(0, 80)}…' : q;
      text = '↩ «$short»\n$text';
    }
    if (preset == null) _controller.clear();
    HapticFeedback.lightImpact();
    setState(() {
      _sending = true;
      _replyTo = null;
    });
    if (_mode == ChatMode.online) {
      final now = DateTime.now().millisecondsSinceEpoch;
      setState(() => _online.add({'in': false, 'text': text, 't': now}));
      _scrollDown();
      Map<String, dynamic> res = {};
      res = await safeCall(
        () => RelayApi.phoenixAskText(text, speak: false),
        <String, dynamic>{},
      );
      if (!mounted) return;
      final answer = (res['answer'] ?? res['error'] ?? '').toString();
      setState(() {
        _sending = false;
        _online.add({
          'in': true,
          'text': answer.isEmpty ? 'ما وصل رد من الإنترنت. تأكد من الاتصال ومن مفتاح الذكاء الاصطناعي.' : answer,
          't': DateTime.now().millisecondsSinceEpoch,
        });
      });
      _scrollDown();
      return;
    }
    final ok = await safeCall(() => RelayApi.send(text), false);
    if (!mounted) return;
    setState(() => _sending = false);
    await _load();
    widget.onChanged();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الرسالة انحفظت محلياً، لكن ما وصل تأكيد الإرسال.'),
        ),
      );
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: RelayMotion.fast,
          curve: RelayMotion.easeOut,
        );
      }
    });
  }

  Future<void> _toggleMirror(bool want) async {
    if (want) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('نسخ المحادثة إلى واتساب؟'),
          content: const Text(
            'محادثتك مغلقة افتراضياً ولا تغادر الجهاز. إذا فعّلت هذا الخيار ستُنسخ رسائل المحادثة إلى واتساب. تقدر توقفه بأي وقت.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('تفعيل')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _mirror = want);
    final saved = await safeCall(() async {
      await RelayApi.setMirror(want);
      return true;
    }, false);
    if (!saved && mounted) setState(() => _mirror = !want);
  }

  void _messageActions(Map<String, dynamic> item) {
    final text = item['text']?.toString() ?? '';
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('نسخ'),
              onTap: () async {
                Navigator.pop(c);
                await Clipboard.setData(ClipboardData(text: text));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ الرسالة')),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: const Text('رد'),
              onTap: () {
                Navigator.pop(c);
                setState(() => _replyTo = item);
              },
            ),
            ListTile(
              leading: const Icon(Icons.send_to_mobile_rounded),
              title: const Text('إرسال إلى واتساب'),
              subtitle: const Text('يفتح واتساب والرسالة جاهزة، وأنت تختار الجهة'),
              onTap: () {
                Navigator.pop(c);
                RelayApi.whatsapp(text);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _poller?.dispose();
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static const _ink = Color(0xFF3A1D14);
  static const _gold = Color(0xFFE8B93C);

  Widget _fox(BuildContext context, double size) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
    padding: EdgeInsets.all(context.s(5)),
    child: ClipOval(
      child: Image.asset(
        AppStyles.hero(context.appStyleId, 'fox_avatar_circle'),
        fit: BoxFit.cover,
        errorBuilder: (c, e, s) => Container(
          color: const Color(0xFF1B8F5A),
          child: const Icon(Icons.pets_rounded, color: Colors.white),
        ),
      ),
    ),
  );

  Widget _headerCard(BuildContext context) {
    final subtitle = switch (_mode) {
      ChatMode.instinct => 'رسائلك مع إنستينكت محفوظة على الجهاز',
      ChatMode.offline => 'نموذج على جهازك، بدون إنترنت',
      ChatMode.online => 'ترسل رسائلك عبر الإنترنت',
    };
    return Container(
      margin: EdgeInsets.fromLTRB(context.s(24), context.s(14), context.s(24), 0),
      padding: EdgeInsets.fromLTRB(context.s(18), context.s(18), context.s(18), context.s(20)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.s(42)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0E8A63), Color(0xFF075C43)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF28C692).withValues(alpha: 0.35),
            blurRadius: context.s(26),
            offset: Offset(0, context.s(8)),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: context.s(80),
            child: Row(
              children: [
                _HeaderCircle(
                  key: const Key('chat_new'),
                  icon: Icons.add_rounded,
                  onTap: () {
                    _controller.clear();
                    setState(() => _replyTo = null);
                    _focus.requestFocus();
                  },
                ),
                Expanded(
                  child: Text(
                    'المحادثة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.s(58),
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                GestureDetector(
                  key: const Key('chat_history'),
                  onTap: () {
                    if (_scroll.hasClients) {
                      _scroll.animateTo(0, duration: RelayMotion.fast, curve: RelayMotion.easeOut);
                    }
                  },
                  child: Container(
                    height: context.s(78),
                    padding: EdgeInsets.symmetric(horizontal: context.s(22)),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(context.s(39)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.history_rounded, color: const Color(0xFF075C43), size: context.s(40)),
                        SizedBox(width: context.s(10)),
                        Text(
                          'السجل',
                          style: TextStyle(
                            fontSize: context.s(28),
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF075C43),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: context.s(8)),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.s(26), color: Colors.white.withValues(alpha: 0.92)),
          ),
          SizedBox(height: context.s(18)),
          _ModeBar(
            mode: _mode,
            onChanged: (m) => setState(() {
              _mode = m;
              _replyTo = null;
            }),
          ),
        ],
      ),
    );
  }

  Widget _statusStrip(BuildContext context) {
    final (text, icon) = switch (_mode) {
      ChatMode.instinct => ('إنستينكت: رسائلك محفوظة على جهازك', Icons.lock_rounded),
      ChatMode.offline => ('أوفلاين: نموذج على جهازك بدون إنترنت', Icons.cloud_off_rounded),
      ChatMode.online => ('أونلاين: عبر الإنترنت، لا تُحفظ في محادثتك', Icons.cloud_rounded),
    };
    return Container(
      key: const Key('chat_status_strip'),
      margin: EdgeInsets.fromLTRB(context.s(24), context.s(18), context.s(24), 0),
      height: context.s(70),
      padding: EdgeInsets.symmetric(horizontal: context.s(26)),
      decoration: BoxDecoration(
        color: const Color(0xFFD9F5E8).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(context.s(30)),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF1FA77D), size: context.s(44)),
          SizedBox(width: context.s(14)),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.s(25),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0B4A38),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        _headerCard(context),
        _statusStrip(context),
        _MirrorRow(on: _mirror, onChanged: _toggleMirror),
        Expanded(child: _buildBody(p)),
        if (_mode != ChatMode.offline) _buildComposer(p),
      ],
    );
  }

  Widget _bubble(BuildContext context, {required bool incoming, required String text, String? timeText, VoidCallback? onLong}) {
    final bubble = GestureDetector(
      onLongPress: onLong,
      child: Container(
        constraints: BoxConstraints(maxWidth: context.s(520)),
        padding: EdgeInsets.fromLTRB(context.s(26), context.s(22), context.s(26), context.s(20)),
        decoration: BoxDecoration(
          color: incoming ? Colors.white : null,
          gradient: incoming
              ? null
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF16A37A), Color(0xFF0A6B4E)],
                ),
          borderRadius: BorderRadius.circular(context.s(34)),
          border: incoming ? Border.all(color: _gold, width: 2) : null,
          boxShadow: [
            BoxShadow(
              color: const Color(0x1A1E5AA8),
              blurRadius: context.s(18),
              offset: Offset(0, context.s(6)),
            ),
          ],
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: context.s(29),
            height: 1.5,
            color: incoming ? _ink : Colors.white,
          ),
        ),
      ),
    );
    final time = timeText == null
        ? const SizedBox.shrink()
        : Padding(
            padding: EdgeInsets.only(top: context.s(8), left: context.s(6), right: context.s(6)),
            child: Text(timeText, style: TextStyle(fontSize: context.s(22), color: const Color(0xFF6A7C8C))),
          );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.s(10)),
      child: Row(
        mainAxisAlignment: incoming ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: incoming
            // RTL: first child is on the right, so the avatar (last) lands at the far left.
            ? [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bubble, time]),
                SizedBox(width: context.s(14)),
                _fox(context, context.s(104)),
              ]
            : [
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [bubble, time]),
              ],
      ),
    );
  }

  Widget _buildBody(RelayPalette p) {
    if (_mode == ChatMode.offline) {
      return ListView(
        padding: EdgeInsets.fromLTRB(context.s(24), context.s(24), context.s(24), context.s(24)),
        children: [
          const EmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'المحادثة المحلية',
            detail:
                'تعمل بالكامل على جهازك بدون إنترنت. ما ترسل شيئاً للسحابة ولا تتحول إلى أي خدمة أخرى.',
          ),
          const SizedBox(height: 12),
          Center(
            child: FilledButton.icon(
              onPressed: RelayApi.openOfflineChat,
              icon: const Icon(Icons.smart_toy_outlined),
              label: const Text('افتح المحادثة المحلية'),
            ),
          ),
        ],
      );
    }
    final items = _mode == ChatMode.online ? _online : _items;
    if (items.isEmpty) {
      final welcome = _mode == ChatMode.online
          ? 'مرحباً! أنا فينكس 🦊\nأجيب على أسئلتك عبر الإنترنت. رسائل هذا الوضع لا تُحفظ في محادثتك.'
          : 'مرحباً! أنا فينكس 🦊\nاكتب أي رسالة أو اختر من الاقتراحات الجاهزة أدناه.';
      return ListView(
        padding: EdgeInsets.fromLTRB(context.s(24), context.s(24), context.s(24), context.s(12)),
        children: [
          _bubble(context, incoming: true, text: welcome),
        ],
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(context.s(24), context.s(14), context.s(24), context.s(8)),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final incoming = item['in'] == true;
        final text = item['text']?.toString() ?? '';
        final ts = (item['t'] as num?)?.toInt() ?? 0;
        final timeText = ts > 0 ? formatClock(DateTime.fromMillisecondsSinceEpoch(ts)) : null;
        return _bubble(
          context,
          incoming: incoming,
          text: text,
          timeText: timeText,
          onLong: () => _messageActions(item),
        );
      },
    );
  }

  Widget _buildComposer(RelayPalette p) {
    final sc = context.relayScale;
    return SafeArea(
      top: false,
      minimum: EdgeInsets.only(bottom: 6 * sc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyTo != null)
            Container(
              width: double.infinity,
              margin: EdgeInsets.fromLTRB(24 * sc, 6 * sc, 24 * sc, 0),
              padding: EdgeInsets.fromLTRB(16 * sc, 6 * sc, 4 * sc, 6 * sc),
              decoration: BoxDecoration(
                color: const Color(0xFFD9F5E8),
                borderRadius: BorderRadius.circular(18 * sc),
              ),
              child: Row(
                children: [
                  Icon(Icons.reply_rounded, size: 18, color: RelayDesign.green),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _replyTo!['text']?.toString() ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 24 * sc, color: RelayDesign.titleInk),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => setState(() => _replyTo = null),
                  ),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(26 * sc, 14 * sc, 26 * sc, 14 * sc),
            child: Wrap(
              key: const Key('chat_suggestions'),
              alignment: WrapAlignment.center,
              spacing: 12 * sc,
              runSpacing: 10 * sc,
              children: _suggestions
                  .map(
                    (text) => GestureDetector(
                      onTap: () => _send(text),
                      child: Container(
                        height: 68 * sc,
                        padding: EdgeInsets.symmetric(horizontal: 26 * sc),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(34 * sc),
                          border: Border.all(color: const Color(0xFF1FA77D), width: 2),
                        ),
                        child: Text(
                          text,
                          style: TextStyle(
                            fontSize: 25 * sc,
                            fontWeight: FontWeight.w700,
                            color: RelayDesign.titleInk,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Container(
            margin: EdgeInsets.fromLTRB(14 * sc, 0, 14 * sc, 8 * sc),
            padding: EdgeInsets.all(12 * sc),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(54 * sc),
              boxShadow: [
                BoxShadow(
                  color: RelayDesign.cardShadow,
                  blurRadius: 20 * sc,
                  offset: Offset(0, 6 * sc),
                ),
              ],
            ),
            child: Row(
              children: [
                GestureDetector(
                  key: const Key('chat_send'),
                  onTap: _sending ? null : () => _send(),
                  child: Container(
                    width: 90 * sc,
                    height: 90 * sc,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF16A37A), Color(0xFF075C43)],
                      ),
                    ),
                    child: Center(
                      child: _sending
                          ? SizedBox(
                              width: 26 * sc,
                              height: 26 * sc,
                              child: const CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                            )
                          : Icon(Icons.send_rounded, size: 42 * sc, color: Colors.white),
                    ),
                  ),
                ),
                SizedBox(width: 14 * sc),
                Expanded(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 26 * sc),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1F5),
                      borderRadius: BorderRadius.circular(45 * sc),
                    ),
                    child: TextField(
                      key: const Key('chat_input'),
                      controller: _controller,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      style: TextStyle(fontSize: 28 * sc, color: RelayDesign.titleInk),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 26 * sc),
                        hintText: _mode == ChatMode.online ? 'اسأل عبر الإنترنت...' : 'اكتب رسالتك...',
                        hintStyle: TextStyle(fontSize: 28 * sc, color: const Color(0xFF8A9AA8)),
                      ),
                    ),
                  ),
                ),
                if (widget.onOpenPhoenix != null) ...[
                  SizedBox(width: 14 * sc),
                  GestureDetector(
                    key: const Key('chat_open_phoenix'),
                    onTap: widget.onOpenPhoenix,
                    child: Tooltip(
                      message: 'تحدث مع فينكس بصوتك',
                      child: Container(
                        width: 90 * sc,
                        height: 90 * sc,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(color: RelayDesign.cardShadow, blurRadius: 12 * sc),
                          ],
                        ),
                        child: Icon(Icons.mic_rounded, size: 46 * sc, color: RelayDesign.green),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCircle extends StatelessWidget {
  const _HeaderCircle({super.key, required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: context.s(80),
        height: context.s(80),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        child: Icon(icon, size: context.s(54), color: const Color(0xFF075C43)),
      ),
    );
  }
}

class _ModeBar extends StatelessWidget {
  const _ModeBar({required this.mode, required this.onChanged});
  final ChatMode mode;
  final ValueChanged<ChatMode> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = {
      ChatMode.instinct: 'Instinct',
      ChatMode.offline: 'محلي',
      ChatMode.online: 'إنترنت',
    };
    // RTL: first child on the right.
    const order = [ChatMode.instinct, ChatMode.online, ChatMode.offline];
    return Row(
      children: [
        for (final m in order)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: m == order.last ? 0 : context.s(14)),
              child: GestureDetector(
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: RelayMotion.fast,
                  height: context.s(70),
                  decoration: BoxDecoration(
                    color: mode == m ? Colors.white : Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(context.s(35)),
                    border: Border.all(
                      color: mode == m ? Colors.white : Colors.white.withValues(alpha: 0.7),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (mode == m) ...[
                        Container(
                          width: context.s(24),
                          height: context.s(24),
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1FC27E)),
                        ),
                        SizedBox(width: context.s(12)),
                      ],
                      Text(
                        labels[m]!,
                        style: TextStyle(
                          fontSize: context.s(28),
                          fontWeight: FontWeight.w800,
                          color: mode == m ? const Color(0xFF075C43) : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MirrorRow extends StatelessWidget {
  const _MirrorRow({required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(context.s(34), context.s(6), context.s(18), 0),
      child: Row(
        children: [
          Icon(
            on ? Icons.lock_open_rounded : Icons.lock_rounded,
            size: context.s(28),
            color: on ? const Color(0xFFB7791F) : RelayDesign.bodyInk,
          ),
          SizedBox(width: context.s(10)),
          Expanded(
            child: Text(
              on ? 'نسخ المحادثة إلى واتساب: مفعّل' : 'المحادثة مغلقة، لا تُنسخ لأي مكان',
              style: TextStyle(fontSize: context.s(23), color: RelayDesign.bodyInk),
            ),
          ),
          Transform.scale(scale: 0.8, child: Switch(value: on, onChanged: onChanged)),
        ],
      ),
    );
  }
}
