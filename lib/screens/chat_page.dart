import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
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

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _items = [];
  Timer? _timer;
  bool _sending = false;
  bool _initialLoad = true;

  static const _suggestions = [
    'ذكرني بعد ساعة أشرب مي',
    'أعطني ملخص عاداتي اليوم',
    'ما هي مواقيت الصلاة اليوم؟',
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  Future<void> _load() async {
    final items = await RelayApi.collection('chat');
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
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;
    if (preset == null) _controller.clear();
    HapticFeedback.lightImpact();
    setState(() => _sending = true);
    final ok = await RelayApi.send(text);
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

  @override
  void dispose() {
    _timer?.cancel();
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
          subtitle: 'رسائلك مع إنستينكت محفوظة على الجهاز',
          leading: widget.onBack != null
              ? PressableScale(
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
                )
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
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.mintSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: p.emerald,
                      size: 19,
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
        Expanded(
          child: _items.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  children: [
                    const EmptyState(
                      icon: Icons.forum_outlined,
                      title: 'ابدأ المحادثة مع إنستينكت',
                      detail: 'اكتب أي رسالة أو اختر من الاقتراحات الجاهزة أدناه.',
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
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
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    final incoming = item['in'] == true;
                    final text = item['text']?.toString() ?? '';
                    final ts = (item['t'] as num?)?.toInt() ?? 0;
                    final timeText = ts > 0
                        ? formatClock(DateTime.fromMillisecondsSinceEpoch(ts))
                        : null;

                    return Align(
                      alignment: incoming
                          ? AlignmentDirectional.centerStart
                          : AlignmentDirectional.centerEnd,
                      child: GestureDetector(
                        onLongPress: () async {
                          await Clipboard.setData(ClipboardData(text: text));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم نسخ الرسالة')),
                            );
                          }
                        },
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                          ),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
                          decoration: BoxDecoration(
                            color: incoming ? p.surface : p.emerald,
                            border: incoming
                                ? Border.all(color: p.line)
                                : null,
                            borderRadius: BorderRadiusDirectional.only(
                              topStart: const Radius.circular(20),
                              topEnd: const Radius.circular(20),
                              bottomStart: Radius.circular(incoming ? 6 : 20),
                              bottomEnd: Radius.circular(incoming ? 20 : 6),
                            ),
                            boxShadow: p.isDark
                                ? null
                                : [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.03,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text,
                                style: TextStyle(
                                  color: incoming
                                      ? p.ink
                                      : (p.isDark
                                            ? const Color(0xFF06251C)
                                            : Colors.white),
                                  fontSize: 14.5,
                                  height: 1.45,
                                ),
                              ),
                              if (timeText != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  timeText,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: incoming
                                        ? p.muted
                                        : (p.isDark
                                              ? const Color(0xFF0A382B)
                                              : Colors.white.withValues(
                                                  alpha: 0.72,
                                                )),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.line)),
          ),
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
                    hintText: 'اكتب رسالتك هنا…',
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
              const SizedBox(width: 8),
              PressableScale(
                onTap: _sending ? null : () => _send(),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: p.emerald,
                    borderRadius: BorderRadius.circular(18),
                  ),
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
            ],
          ),
        ),
      ],
    );
  }
}
