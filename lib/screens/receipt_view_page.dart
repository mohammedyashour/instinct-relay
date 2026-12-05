import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

typedef ReceiptsSource = Future<List<Map<String, dynamic>>> Function();

Future<List<Map<String, dynamic>>> dashboardReceipts() async {
  final d = await RelayApi.dashboard();
  return ((d['receipts'] as List?) ?? const [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

String receiptStatusLabel(Map<String, dynamic> r) {
  final reason = r['reason']?.toString() ?? '';
  if (reason.startsWith('partial_')) return 'نُفّذ جزئياً';
  return switch (r['status']?.toString()) {
    'executed' => 'نُفّذ',
    'delivered' => 'وصل',
    'failed' => 'فشل',
    _ => 'غير معروف',
  };
}

/// Standalone list + details for command receipts (read-only).
class ReceiptViewPage extends StatefulWidget {
  const ReceiptViewPage({super.key, required this.onBack, this.source});
  final VoidCallback onBack;
  final ReceiptsSource? source;

  @override
  State<ReceiptViewPage> createState() => _ReceiptViewPageState();
}

class _ReceiptViewPageState extends State<ReceiptViewPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await (widget.source ?? dashboardReceipts)();
      l.sort(
        (a, b) => ((b['t'] as num?) ?? 0).compareTo((a['t'] as num?) ?? 0),
      );
      if (mounted)
        setState(() {
          _items = l;
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _failed = true;
          _loading = false;
        });
    }
  }

  String _time(Object? t) {
    final n = t is num ? t.toInt() : 0;
    if (n <= 0) return '—';
    final d = DateTime.fromMillisecondsSinceEpoch(n);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  Color _color(RelayPalette p, Map<String, dynamic> r) {
    final l = receiptStatusLabel(r);
    return l == 'نُفّذ'
        ? p.emerald
        : l == 'فشل'
        ? p.danger
        : l == 'نُفّذ جزئياً'
        ? p.amber
        : p.muted;
  }

  void _details(Map<String, dynamic> r) {
    final p = context.palette;
    final keys = r.keys.toList()..sort();
    final text = keys.map((k) => '$k: ${r[k]}').join('\n');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${r['cmd'] ?? 'أمر'} · ${receiptStatusLabel(r)}',
                style: TextStyle(
                  color: p.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _time(r['t']),
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: SelectableText(
                      text,
                      key: const Key('rc_detail_text'),
                      style: TextStyle(
                        color: p.ink,
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('rc_copy'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (c.mounted) Navigator.pop(c);
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('نسخ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'الإيصالات',
          subtitle: 'نتيجة تنفيذ كل أمر',
          leading: RoundBackButton(onTap: widget.onBack),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _failed
              ? const EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'تعذّر تحميل الإيصالات',
                  detail: 'جرّب لاحقاً',
                )
              : _items.isEmpty
              ? const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'ما في إيصالات',
                  detail: 'بتظهر هنا بعد وصول أوامر',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: _items.length,
                  itemBuilder: (c, i) {
                    final r = _items[i];
                    return SurfaceCard(
                      key: Key('rc_item_$i'),
                      margin: const EdgeInsets.only(bottom: 8),
                      onTap: () => _details(r),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r['cmd'] ?? 'أمر'}',
                                  style: TextStyle(
                                    color: p.ink,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  _time(r['t']),
                                  style: TextStyle(
                                    color: p.muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusPill(
                            label: receiptStatusLabel(r),
                            color: _color(p, r),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
