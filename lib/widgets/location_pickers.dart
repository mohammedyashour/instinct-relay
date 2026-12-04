import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cities_data.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Arabic display name of a [Country] (falls back to the English name).
String countryArabicName(BuildContext context, Country c) =>
    c.getTranslatedName(context) ?? c.name;

/// Finds a country by the Arabic name that was saved earlier.
Country? findCountryByArabicName(BuildContext context, String name) {
  if (name.trim().isEmpty) return null;
  for (final c in CountryService().getAll()) {
    if (countryArabicName(context, c) == name) return c;
  }
  return null;
}

/// Country list with flags, Arabic names and search (package: country_picker, MIT).
void pickCountry(
  BuildContext context, {
  required ValueChanged<Country> onSelect,
}) {
  HapticFeedback.selectionClick();
  final p = context.palette;
  showCountryPicker(
    context: context,
    showPhoneCode: false,
    favorite: const ['PS', 'JO', 'EG', 'SA'],
    useSafeArea: true,
    moveAlongWithKeyboard: true,
    onSelect: onSelect,
    countryListTheme: CountryListThemeData(
      backgroundColor: p.surface,
      flagSize: 26,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      bottomSheetHeight: MediaQuery.sizeOf(context).height * 0.8,
      textStyle: TextStyle(fontSize: 15.5, color: p.ink, fontWeight: FontWeight.w600),
      searchTextStyle: TextStyle(fontSize: 15, color: p.ink),
      inputDecoration: InputDecoration(
        hintText: 'ابحث عن دولة',
        prefixIcon: Icon(Icons.search_rounded, color: p.muted),
      ),
    ),
  );
}

/// City sheet from the offline list for [countryCode]; always offers a manual entry.
Future<String?> pickCity(BuildContext context, {required String? countryCode}) {
  HapticFeedback.selectionClick();
  final cities = kCitiesByCountry[countryCode] ?? const <String>[];
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _CitySheet(cities: cities),
  );
}

class _CitySheet extends StatefulWidget {
  const _CitySheet({required this.cities});
  final List<String> cities;

  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  String _norm(String s) => s
      .replaceAll(RegExp('[\u064B-\u065F]'), '')
      .replaceAll(RegExp('[إأآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .trim();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _norm(_q.text);
    final shown = q.isEmpty
        ? widget.cities
        : widget.cities.where((c) => _norm(c).contains(q)).toList();
    final typed = _q.text.trim();
    final exact = widget.cities.any((c) => _norm(c) == q);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'اختر المدينة',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.ink),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: widget.cities.isEmpty
                      ? 'اكتب اسم مدينتك'
                      : 'ابحث أو اكتب اسم مدينتك',
                  prefixIcon: Icon(Icons.search_rounded, color: p.muted),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView(
                  children: [
                    for (final c in shown)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SurfaceCard(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          color: p.canvas,
                          onTap: () => Navigator.pop(context, c),
                          child: Row(
                            children: [
                              Icon(Icons.location_city_rounded, color: p.emerald, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  c,
                                  style: TextStyle(fontWeight: FontWeight.w600, color: p.ink),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (typed.isNotEmpty && !exact)
                      SurfaceCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        color: p.mintSoft,
                        borderColor: p.emerald,
                        onTap: () => Navigator.pop(context, typed),
                        child: Row(
                          children: [
                            Icon(Icons.edit_location_alt_rounded, color: p.emerald, size: 20),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'استخدم "$typed"',
                                style: TextStyle(fontWeight: FontWeight.w800, color: p.emerald),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (shown.isEmpty && typed.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'اكتب اسم مدينتك في الأعلى.',
                          style: TextStyle(color: p.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
