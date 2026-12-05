import 'package:flutter/material.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class LogPage extends StatefulWidget {
  const LogPage({super.key, required this.onChanged, required this.onBack});

  final VoidCallback onChanged;
  final VoidCallback onBack;

  @override
  State<LogPage> createState() => _LogPageState();
}

class _LogPageState extends State<LogPage> {
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _receipts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await RelayApi.collection('log');
    var receipts = <Map<String, dynamic>>[];
    try {
      final dash = await RelayApi.dashboard();
      receipts = ((dash['receipts'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _items = values.reversed.toList();
        _receipts = receipts;
        _loading = false;
      });
    }
  }

  /// Newest receipt with the same command text and the closest timestamp.
  Map<String, dynamic>? _receiptFor(Map<String, dynamic> item) {
    if (_receipts.isEmpty) return null;
    final cmd = (item['type'] ?? item['cmd'])?.toString() ?? '';
    if (cmd.isEmpty) return null;
    final t = (item['t'] as num?)?.toInt() ?? 0;
    Map<String, dynamic>? best;
    var bestDiff = -1;
    for (final r in _receipts) {
      if (r['cmd']?.toString() != cmd) continue;
      final rt = (r['t'] as num?)?.toInt() ?? 0;
      final diff = (rt - t).abs();
      final bestT = best == null ? 0 : ((best['t'] as num?)?.toInt() ?? 0);
      if (best == null || diff < bestDiff || (diff == bestDiff && rt > bestT)) {
        best = r;
        bestDiff = diff;
      }
    }
    return best;
  }

  static String _reasonText(String reason) {
    switch (reason) {
      case 'muted_dnd':
        return 'الوضع الصامت / عدم الإزعاج';
      case 'focus_mode':
        return 'وضع التركيز';
      case 'empty_text':
        return 'نص فارغ';
      case 'invalid_reminder':
        return 'تذكير غير صالح';
      case 'unsupported_type':
        return 'نوع غير مدعوم';
      case 'partial_speak_skipped_dnd':
        return 'بدون كلام (عدم الإزعاج)';
      case 'partial_speak_skipped_focus':
        return 'بدون كلام (وضع التركيز)';
      case 'partial_call_needs_tap':
        return 'المكالمة تحتاج ضغطة';
    }
    if (reason.startsWith('error_')) {
      final name = reason.substring(6);
      return name.isEmpty ? 'خطأ' : 'خطأ · $name';
    }
    return reason;
  }

  Widget? _statusChip(RelayPalette p, Map<String, dynamic> item) {
    final r = _receiptFor(item);
    if (r == null) return null;
    final status = r['status']?.toString() ?? '';
    final reason = r['reason']?.toString() ?? '';
    if (reason.startsWith('partial_')) {
      return StatusPill(
        label: 'نُفّذ جزئياً · ${_reasonText(reason)}',
        color: p.amber,
        icon: Icons.pie_chart_outline_rounded,
      );
    }
    switch (status) {
      case 'executed':
        return StatusPill(
          label: 'نُفّذ',
          color: p.emerald,
          icon: Icons.check_circle_rounded,
        );
      case 'delivered':
        return StatusPill(
          label: 'وصل',
          color: p.muted,
          icon: Icons.download_done_rounded,
        );
      case 'failed':
        final why = _reasonText(reason);
        return StatusPill(
          label: why.isEmpty ? 'فشل' : 'فشل · $why',
          color: p.danger,
          icon: Icons.error_outline_rounded,
        );
    }
    return null;
  }

  Future<void> _confirmClear() async {
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح السجل'),
        content: const Text('هل تريد مسح جميع سجلات الأوامر المحفوظة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await RelayApi.clearLogs();
      await _load();
      widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        PageHeader(
          title: 'سجل الأوامر',
          subtitle: 'آخر النشاطات الواصلة إلى الجهاز',
          leading: RoundBackButton(onTap: widget.onBack),
          trailing: _items.isNotEmpty
              ? IconButton(
                  onPressed: _confirmClear,
                  icon: Icon(Icons.delete_sweep_outlined, color: p.danger),
                  tooltip: 'مسح السجل',
                )
              : null,
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: p.emerald))
              : _items.isEmpty
              ? const EmptyState(
                  icon: Icons.history_rounded,
                  title: 'السجل فاضي',
                  detail: 'الأوامر والتنبيهات الجديدة رح تظهر هون.',
                )
              : RefreshIndicator(
                  color: p.emerald,
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final ts = (item['t'] as num?)?.toInt() ?? 0;
                      final time = ts > 0
                          ? '${formatDateArabic(ts)} · ${formatClock(DateTime.fromMillisecondsSinceEpoch(ts))}'
                          : 'الآن';
                      return SurfaceCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: p.mintSoft,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                Icons.bolt_rounded,
                                color: p.emerald,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item['type']?.toString() ?? 'نشاط',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                            color: p.ink,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        time,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: p.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_statusChip(p, item) case final chip?) ...[
                                    const SizedBox(height: 6),
                                    chip,
                                  ],
                                  if ((item['info']?.toString() ?? '')
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Text(
                                      item['info'].toString(),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: p.muted,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
