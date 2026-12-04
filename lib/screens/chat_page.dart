import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../services/safe_call.dart';
import '../widgets/app_poller.dart';
import '../widgets/fanak_mascot.dart';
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
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'المحادثة',
          subtitle: switch (_mode) {
            ChatMode.instinct => 'رسائلك مع إنستينكت محفوظة على الجهاز',
            ChatMode.offline => 'نموذج على جهازك، بدون إنترنت',
            ChatMode.online => 'ترسل رسائلك عبر الإنترنت',
          },
          leading: widget.onBack != null
              ? RoundBackButton(onTap: widget.onBack)
              : Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.mintSoft,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: p.line),
                  ),
                  child: Center(
                    child: FanakMascot(
                      points: widget.points,
                      mood: FanakMood.happy,
                      size: 38,
                      animate: false,
                    ),
                  ),
                ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onOpenPhoenix != null) ...[
                PressableScale(
                  onTap: widget.onOpenPhoenix,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: p.mintSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.graphic_eq_rounded, color: p.emerald, size: 18),
                        const SizedBox(width: 5),
                        Text(
                          'فينكس',
                          style: TextStyle(
                            color: p.emerald,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              StatusPill(
                dot: true,
                label: widget.serviceEnabled ? 'متصل' : 'محلي',
                color: widget.serviceEnabled ? p.emerald : p.muted,
              ),
            ],
          ),
        ),
        _ModeBar(
          mode: _mode,
          onChanged: (m) => setState(() {
            _mode = m;
            _replyTo = null;
          }),
        ),
        _MirrorRow(on: _mirror, onChanged: _toggleMirror),
        Expanded(child: _buildBody(p)),
        if (_mode != ChatMode.offline) _buildComposer(p),
      ],
    );
  }

  Widget _buildBody(RelayPalette p) {
    if (_mode == ChatMode.offline) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          EmptyState(
            icon: Icons.forum_outlined,
            title: _mode == ChatMode.online
                ? 'اسأل عبر الإنترنت'
                : 'ابدأ المحادثة مع إنستينكت',
            detail: _mode == ChatMode.online
                ? 'رسائل هذا الوضع تُرسل للإنترنت ولا تُحفظ في محادثتك.'
                : 'اكتب أي رسالة أو اختر من الاقتراحات الجاهزة أدناه.',
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: _suggestions
                .map(
                  (text) => PressableScale(
                    onTap: () => _send(text),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: p.line),
                      ),
                      child: Text(
                        text,
                        style: TextStyle(
                          color: p.emerald,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final incoming = item['in'] == true;
        final text = item['text']?.toString() ?? '';
        final ts = (item['t'] as num?)?.toInt() ?? 0;
        final timeText = ts > 0
            ? formatClock(DateTime.fromMillisecondsSinceEpoch(ts))
            : null;
        final fg = incoming
            ? p.ink
            : (p.isDark ? const Color(0xFF06251C) : Colors.white);
        return Align(
          alignment: incoming
              ? AlignmentDirectional.centerStart
              : AlignmentDirectional.centerEnd,
          child: GestureDetector(
            onLongPress: () => _messageActions(item),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.78,
              ),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
              decoration: BoxDecoration(
                color: incoming ? p.surface : null,
                gradient: incoming
                    ? null
                    : LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [p.emeraldGlow, p.emerald],
                      ),
                border: incoming && p.isDark ? Border.all(color: p.line) : null,
                boxShadow: incoming && !p.isDark ? RelayStyle.softShadow : null,
                borderRadius: BorderRadiusDirectional.only(
                  topStart: const Radius.circular(22),
                  topEnd: const Radius.circular(22),
                  bottomStart: Radius.circular(incoming ? 6 : 22),
                  bottomEnd: Radius.circular(incoming ? 22 : 6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    style: TextStyle(color: fg, fontSize: 14.5, height: 1.45),
                  ),
                  if (timeText != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      timeText,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: incoming ? p.muted : fg.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildComposer(RelayPalette p) {
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(RelayStyle.radiusCard),
        ),
        boxShadow: p.isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0A241B).withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_replyTo != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                decoration: BoxDecoration(
                  color: p.mintSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.reply_rounded, size: 16, color: p.emerald),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _replyTo!['text']?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: p.ink),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
                      onPressed: () => setState(() => _replyTo = null),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: _mode == ChatMode.online
                            ? 'اسأل عبر الإنترنت…'
                            : 'اكتب رسالتك هنا…',
                        filled: true,
                        fillColor: p.canvas,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(color: p.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(color: p.line),
                        ),
                      ),
                    ),
                  ),
                  if (widget.onOpenPhoenix != null) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: Material(
                        color: p.mintSoft,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: widget.onOpenPhoenix,
                          child: Tooltip(
                            message: 'تحدث مع فينكس بصوتك',
                            child: Icon(Icons.mic_rounded, color: p.emerald, size: 23),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Material(
                      color: p.emerald,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _sending ? null : () => _send(),
                        child: Center(
                          child: _sending
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  Icons.send_rounded,
                                  size: 21,
                                  color: p.isDark
                                      ? const Color(0xFF06251C)
                                      : Colors.white,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
    final p = context.palette;
    const labels = {
      ChatMode.instinct: ('Instinct', 'مساعدك'),
      ChatMode.offline: ('محلي', 'بدون إنترنت'),
      ChatMode.online: ('إنترنت', 'عبر الشبكة'),
    };
    final onColor = p.isDark ? const Color(0xFF06251C) : Colors.white;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          for (final m in ChatMode.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: PressableScale(
                  onTap: () => onChanged(m),
                  child: AnimatedContainer(
                    duration: RelayMotion.fast,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      gradient: mode == m
                          ? LinearGradient(colors: [p.emeraldGlow, p.emerald])
                          : null,
                      color: mode == m ? null : p.surface,
                      borderRadius: BorderRadius.circular(RelayStyle.radiusPill),
                      border: Border.all(color: mode == m ? p.emerald : p.line),
                      boxShadow: mode == m
                          ? [
                              BoxShadow(
                                color: p.emerald.withOpacity(0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              )
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          labels[m]!.$1,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: mode == m ? onColor : p.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          labels[m]!.$2,
                          style: TextStyle(
                            fontSize: 11,
                            color: mode == m ? onColor.withOpacity(0.85) : p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MirrorRow extends StatelessWidget {
  const _MirrorRow({required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 10, 4),
      child: Row(
        children: [
          Icon(on ? Icons.lock_open_rounded : Icons.lock_rounded, size: 15, color: on ? p.amber : p.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              on ? 'نسخ المحادثة إلى واتساب: مفعّل' : 'المحادثة مغلقة، لا تُنسخ لأي مكان',
              style: TextStyle(fontSize: 11.5, color: p.muted),
            ),
          ),
          Transform.scale(
            scale: 0.8,
            child: Switch(value: on, onChanged: onChanged),
          ),
        ],
      ),
    );
  }
}
