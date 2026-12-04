import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../services/safe_call.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class MemoryPage extends StatefulWidget {
  const MemoryPage({super.key});

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  final _search = TextEditingController();
  Map<String, dynamic>? _memory;
  bool _loading = true;
  String? _selectedSection;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final value = await safeCall<Object?>(RelayApi.memory, null);
    if (!mounted) return;
    setState(() {
      _memory = value is Map ? Map<String, dynamic>.from(value) : null;
      _loading = false;
    });
  }

  Future<void> _confirmClear() async {
    final p = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح نسخة الذاكرة'),
        content: const Text(
          'هل أنت متأكد من حذف نسخة الذاكرة المخزنة على هذا الجهاز؟',
        ),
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
    if (confirmed == true) {
      await safeCall(() async {
        await RelayApi.clearMemory();
      }, null);
      await _load();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items =
        (_memory?['items'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        <Map<String, dynamic>>[];

    final sections = <String>{
      for (final item in items)
        if ((item['section']?.toString().trim() ?? '').isNotEmpty)
          item['section'].toString().trim(),
    }.toList();

    final query = _search.text.trim().toLowerCase();
    final visible = items.where((e) {
      final section = (e['section']?.toString() ?? '').trim();
      final matchesSection =
          _selectedSection == null || section == _selectedSection;
      final matchesQuery =
          query.isEmpty ||
          '${e['text'] ?? ''} $section'.toLowerCase().contains(query);
      return matchesSection && matchesQuery;
    }).toList();

    return Column(
      children: [
        PageHeader(
          title: 'الذاكرة',
          subtitle: 'معلوماتك المهمة محفوظة ومشفرة محلياً',
          trailing: PressableScale(
            onTap: () => RelayApi.whatsapp('أضف للذاكرة: '),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: p.emerald,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                Icons.add_rounded,
                color: p.isDark ? const Color(0xFF06251C) : Colors.white,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'ابحث في ذاكرتك…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded, size: 19),
                    )
                  : null,
            ),
          ),
        ),
        if (!_loading && _memory != null && sections.isNotEmpty)
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              children: [
                _SectionPill(
                  label: 'الكل (${items.length})',
                  selected: _selectedSection == null,
                  onTap: () => setState(() => _selectedSection = null),
                ),
                ...sections.map(
                  (sec) => Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: _SectionPill(
                      label: sec,
                      selected: _selectedSection == sec,
                      onTap: () => setState(() => _selectedSection = sec),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (!_loading && _memory != null && sections.isNotEmpty)
          const SizedBox(height: 10),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: p.emerald))
              : _memory == null
              ? EmptyState(
                  icon: Icons.auto_awesome_outlined,
                  title: 'ما في ذاكرة معروضة حالياً',
                  detail: 'اطلب من إنستينكت يرسل لقطة الذاكرة.',
                  action: FilledButton.icon(
                    onPressed: () =>
                        RelayApi.whatsapp('حدّث الذاكرة بالتطبيق'),
                    icon: const Icon(Icons.sync_rounded),
                    label: const Text('طلب لقطة الذاكرة'),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: p.emerald,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _memory!['at'] is num
                                ? 'آخر تحديث ${formatDateArabic((_memory!['at'] as num).toInt() * 1000)} · مشفرة محلياً'
                                : 'لقطة الذاكرة الحالية · مشفرة محلياً',
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (visible.isEmpty)
                      const EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'ما لقينا نتيجة',
                        detail: 'جرّب كلمة بحث ثانية أو اعرض كل الأقسام.',
                      ),
                    ...visible.map((item) {
                      final text = item['text']?.toString() ?? '';
                      final section =
                          item['section']?.toString().trim() ?? 'معلومة';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.mintSoft,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      section.isEmpty ? 'معلومة' : section,
                                      style: TextStyle(
                                        color: p.emerald,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: text),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text('تم نسخ النص'),
                                          ),
                                        );
                                      }
                                    },
                                    icon: Icon(
                                      Icons.copy_rounded,
                                      size: 17,
                                      color: p.muted,
                                    ),
                                    tooltip: 'نسخ',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                text,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.5,
                                  color: p.ink,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: () => RelayApi.whatsapp(
                                      'عدّل بالذاكرة: "$text" ← ',
                                    ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 17,
                                    ),
                                    label: const Text('تعديل'),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    onPressed: () => RelayApi.whatsapp(
                                      'احذف من الذاكرة: "$text"',
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: p.danger,
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('حذف'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () =>
                                RelayApi.whatsapp('أضف للذاكرة: '),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('أضف للذاكرة'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                RelayApi.whatsapp('حدّث الذاكرة بالتطبيق'),
                            icon: const Icon(Icons.sync_rounded),
                            label: const Text('تحديث'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: _confirmClear,
                        style: TextButton.styleFrom(foregroundColor: p.danger),
                        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: const Text('امسح نسخة الذاكرة من الجهاز'),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _SectionPill extends StatelessWidget {
  const _SectionPill({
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
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: RelayMotion.fast,
        curve: RelayMotion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? p.emerald : p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? p.emerald : p.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? (p.isDark ? const Color(0xFF06251C) : Colors.white)
                : p.muted,
          ),
        ),
      ),
    );
  }
}
