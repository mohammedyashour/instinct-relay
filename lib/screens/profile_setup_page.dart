import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/relay_api.dart';
import '../theme/app_theme.dart';
import '../widgets/location_pickers.dart';
import '../widgets/ui_kit.dart';

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({
    super.key,
    required this.onDone,
    this.onBack,
    this.initialName = '',
    this.initialCountry = '',
    this.initialBirthDate = '',
    this.initialReligion = 'muslim',
    this.isOnboarding = true,
  });

  final VoidCallback onDone;
  final VoidCallback? onBack;
  final String initialName;
  final String initialCountry;
  final String initialBirthDate;
  final String initialReligion;
  final bool isOnboarding;

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  late final TextEditingController _name;
  String _country = '';
  String _birthDate = '';
  String _religion = 'muslim';
  String? _error;
  bool _saving = false;

  /// Prayer-city index used by the native layer for the six built-in cities.
  static const _prayerCities = ['غزة', 'نابلس', 'القدس', 'الخليل', 'رام الله', 'عمّان'];

  Country? _countryObj;
  String _city = '';

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialName);
    _country = widget.initialCountry;
    _birthDate = widget.initialBirthDate;
    _religion = widget.initialReligion == 'christian' ? 'christian' : 'muslim';
    _loadExisting();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _countryObj ??= findCountryByArabicName(context, _country);
  }

  Future<void> _loadExisting() async {
    try {
      final prof = await RelayApi.getProfile();
      if (!mounted) return;
      setState(() {
        if (_name.text.isEmpty && (prof['name']?.toString() ?? '').isNotEmpty) {
          _name.text = prof['name'].toString();
        }
        if (_country.isEmpty && (prof['country']?.toString() ?? '').isNotEmpty) {
          _country = prof['country'].toString();
          _countryObj = findCountryByArabicName(context, _country);
        }
        if (_birthDate.isEmpty &&
            (prof['birthDate']?.toString() ?? '').isNotEmpty) {
          _birthDate = prof['birthDate'].toString();
        }
        final rel = prof['religion']?.toString();
        if (rel == 'christian' || rel == 'muslim') _religion = rel!;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pickCountry() {
    pickCountry(
      context,
      onSelect: (c) {
        final name = countryArabicName(context, c);
        setState(() {
          if (_countryObj?.countryCode != c.countryCode) _city = '';
          _countryObj = c;
          _country = name;
          _error = null;
        });
      },
    );
  }

  Future<void> _pickCity() async {
    if (_countryObj == null) {
      setState(() => _error = 'اختر الدولة أولاً.');
      return;
    }
    final chosen = await pickCity(context, countryCode: _countryObj!.countryCode);
    if (chosen != null && mounted) {
      setState(() {
        _city = chosen;
        _error = null;
      });
    }
  }

  Future<void> _pickBirthDate() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    DateTime initial = DateTime(2000, 1, 1);
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(_birthDate)) {
      final parts = _birthDate.split('-');
      initial = DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
    }
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(1920),
      lastDate: now,
      initialDate: initial.isAfter(now) ? now : initial,
    );
    if (picked != null) {
      setState(() {
        _birthDate =
            '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'يرجى كتابة اسمك الكامل.');
      return;
    }
    if (_country.isEmpty) {
      setState(() => _error = 'يرجى اختيار الدولة.');
      return;
    }
    if (_city.isEmpty) {
      setState(() => _error = 'يرجى اختيار المدينة.');
      return;
    }
    if (_birthDate.isEmpty) {
      setState(() => _error = 'يرجى اختيار تاريخ الميلاد.');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _saving = true;
      _error = null;
    });
    await RelayApi.saveProfile(
      name: name,
      country: _country,
      birthDate: _birthDate,
      religion: _religion,
    );
    // City is stored as extra preferences; the native layer reads them for prayer times.
    await RelayApi.preference('city_name', _city).catchError((_) => false);
    await RelayApi.preference('country_code', _countryObj?.countryCode ?? '')
        .catchError((_) => false);
    final idx = _prayerCities.indexOf(_city);
    if (idx >= 0) {
      await RelayApi.preference('city', idx).catchError((_) => false);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
            if (widget.isOnboarding)
              StatusPill(
                label: 'الخطوة 1 من 2',
                color: p.emerald,
                icon: Icons.person_outline_rounded,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [p.heroStart, p.heroMid, p.heroEnd],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'عرّفنا عليك',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'تُحفظ بياناتك مشفرة على جهازك لتخصيص تجربتك ومواقيت العبادة.',
                      style: TextStyle(
                        color: Color(0xFFD5EFE3),
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Image.asset(
                'assets/images/fanak_hero.png',
                width: 82,
                height: 82,
                fit: BoxFit.contain,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          padding: const EdgeInsets.all(18),
          radius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: const InputDecoration(
                  labelText: 'الاسم الكامل',
                  hintText: 'مثال: محمد عاشور',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 12),
              SurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                radius: 16,
                color: p.canvas,
                onTap: _pickCountry,
                child: Row(
                  children: [
                    _countryObj == null
                        ? Icon(Icons.public_rounded, color: p.emerald, size: 21)
                        : Text(_countryObj!.flagEmoji, style: const TextStyle(fontSize: 24)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الدولة',
                            style: TextStyle(fontSize: 11.5, color: p.muted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _country.isEmpty ? 'اختر دولتك' : _country,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: _country.isEmpty ? p.muted : p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: p.muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                radius: 16,
                color: p.canvas,
                onTap: _pickCity,
                child: Row(
                  children: [
                    Icon(Icons.location_city_rounded, color: p.emerald, size: 21),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('المدينة', style: TextStyle(fontSize: 11.5, color: p.muted)),
                          const SizedBox(height: 2),
                          Text(
                            _city.isEmpty
                                ? (_countryObj == null ? 'اختر الدولة أولاً' : 'اختر مدينتك')
                                : _city,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: _city.isEmpty ? p.muted : p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.keyboard_arrow_down_rounded, color: p.muted),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                radius: 16,
                color: p.canvas,
                onTap: _pickBirthDate,
                child: Row(
                  children: [
                    Icon(Icons.cake_outlined, color: p.emerald, size: 21),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تاريخ الميلاد',
                            style: TextStyle(fontSize: 11.5, color: p.muted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _birthDate.isEmpty
                                ? 'اختر تاريخ ميلادك'
                                : _birthDate,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: _birthDate.isEmpty ? p.muted : p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.calendar_today_rounded, size: 18, color: p.muted),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'الديانة',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'تُستخدم لإظهار مواقيت وتنبيهات الصلوات للمسلمين فقط.',
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ReligionCard(
                      icon: Icons.mosque_rounded,
                      title: 'مسلم',
                      subtitle: 'مع تتبع الصلوات',
                      selected: _religion == 'muslim',
                      onTap: () => setState(() => _religion = 'muslim'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ReligionCard(
                      icon: Icons.church_rounded,
                      title: 'مسيحي',
                      subtitle: 'بدون تتبع الصلوات',
                      selected: _religion == 'christian',
                      onTap: () => setState(() => _religion = 'christian'),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(
                    color: p.danger,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: Icon(
                    widget.isOnboarding
                        ? Icons.arrow_back_rounded
                        : Icons.check_rounded,
                  ),
                  label: Text(
                    _saving
                        ? 'جاري الحفظ…'
                        : (widget.isOnboarding ? 'حفظ والمتابعة' : 'حفظ التعديلات'),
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

class _ReligionCard extends StatelessWidget {
  const _ReligionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? p.mintSoft : p.canvas,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? p.emerald : p.line,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 28,
              color: selected ? p.emerald : p.muted,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
                color: selected ? p.emerald : p.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}
