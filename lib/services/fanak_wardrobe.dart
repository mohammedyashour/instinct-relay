import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_coins.dart';
import 'game_points.dart';

/// Expressive choreography modes for Fanak.
enum FanakDance {
  idle,
  happyBounce,
  wave,
  dabke,
  groove,
  victory,
  spin,
  backflip,
}

/// Full-body outfits rendered by FanakMascot.
enum FanakCostume {
  none,
  hoodie,
  pajama,
  sport,
  explorer,
  thobe,
  knight,
  ninja,
  astronaut,
  chef,
  construction,
  sailor,
  graduation,
}

/// Backdrop themes for the Fanak showcase stage.
enum FanakStageTheme { mint, desert, sky, night, party }

/// Slot for extra wardrobe accessories so items layer cleanly.
enum FanakAccessorySlot { headwear, eyewear, handheld, aura }

class FanakDanceMeta {
  const FanakDanceMeta({
    required this.dance,
    required this.name,
    required this.subtitle,
    required this.emoji,
    required this.unlockLevel,
    required this.pointsCost,
    this.free = false,
  });

  final FanakDance dance;
  final String name;
  final String subtitle;
  final String emoji;
  final int unlockLevel;
  final int pointsCost;
  final bool free;

  String get id => 'dance_${dance.name}';
}

class FanakCostumeMeta {
  const FanakCostumeMeta({
    required this.costume,
    required this.name,
    required this.subtitle,
    required this.emoji,
    required this.accent,
    required this.unlockLevel,
    required this.pointsCost,
    this.free = false,
  });

  final FanakCostume costume;
  final String name;
  final String subtitle;
  final String emoji;
  final Color accent;
  final int unlockLevel;
  final int pointsCost;
  final bool free;

  String get id => 'costume_${costume.name}';
  ItemRarity get rarity => rarityForPrice(pointsCost);
}

class FanakAccessoryMeta {
  const FanakAccessoryMeta({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.emoji,
    required this.slot,
    required this.accent,
    required this.unlockLevel,
    required this.pointsCost,
    this.free = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final String emoji;
  final FanakAccessorySlot slot;
  final Color accent;
  final int unlockLevel;
  final int pointsCost;
  final bool free;
}

class FanakStageMeta {
  const FanakStageMeta({
    required this.theme,
    required this.name,
    required this.subtitle,
    required this.emoji,
    required this.colors,
    required this.unlockLevel,
    required this.pointsCost,
    this.free = false,
  });

  final FanakStageTheme theme;
  final String name;
  final String subtitle;
  final String emoji;
  final List<Color> colors;
  final int unlockLevel;
  final int pointsCost;
  final bool free;

  String get id => 'stage_${theme.name}';
}

const kFanakDances = <FanakDanceMeta>[
  FanakDanceMeta(
    dance: FanakDance.idle,
    name: 'وقفة هادئة',
    subtitle: 'تنفس لطيف وهز ذيل طبيعي',
    emoji: '🦊',
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakDanceMeta(
    dance: FanakDance.happyBounce,
    name: 'قفزة الفرح',
    subtitle: 'قفزات مرحة ورفرفة الأذنين',
    emoji: '✨',
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakDanceMeta(
    dance: FanakDance.wave,
    name: 'تحية فنك',
    subtitle: 'تلويح ودود باليد وابتسامة',
    emoji: '👋',
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakDanceMeta(
    dance: FanakDance.dabke,
    name: 'الدبكة التراثية',
    subtitle: 'خطوات إيقاعية يميناً ويساراً',
    emoji: '🪘',
    unlockLevel: 2,
    pointsCost: 80,
  ),
  FanakDanceMeta(
    dance: FanakDance.groove,
    name: 'رقصة الإيقاع',
    subtitle: 'تمايل موسيقي مع نوتات طائرة',
    emoji: '🎵',
    unlockLevel: 3,
    pointsCost: 120,
  ),
  FanakDanceMeta(
    dance: FanakDance.victory,
    name: 'رقصة النصر',
    subtitle: 'رفع اليدين باحتفال ولمعان النجوم',
    emoji: '🏆',
    unlockLevel: 4,
    pointsCost: 160,
  ),
  FanakDanceMeta(
    dance: FanakDance.spin,
    name: 'الدوران السريع',
    subtitle: 'التفاف رشيق مع قفزة خفيفة',
    emoji: '🌀',
    unlockLevel: 5,
    pointsCost: 200,
  ),
  FanakDanceMeta(
    dance: FanakDance.backflip,
    name: 'الشقلبة البهلوانية',
    subtitle: 'قفزة عالية وشقلبة 360 درجة',
    emoji: '🤸',
    unlockLevel: 6,
    pointsCost: 280,
  ),
];

const kFanakCostumes = <FanakCostumeMeta>[
  FanakCostumeMeta(
    costume: FanakCostume.none,
    name: 'المظهر الأصلي',
    subtitle: 'فراء فنك الطبيعي الدافئ',
    emoji: '🦊',
    accent: Color(0xFFE88C3C),
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.hoodie,
    name: 'هودي فنك الأخضر',
    subtitle: 'الهودي الأيقوني بشعار N الأبيض',
    emoji: '🧥',
    accent: Color(0xFF0E6B53),
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.pajama,
    name: 'بيجامة النجوم',
    subtitle: 'طقم مريح مزيّن بالنجوم والهلال',
    emoji: '🌙',
    accent: Color(0xFF3E4E88),
    unlockLevel: 1,
    pointsCost: 60,
    free: true,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.sport,
    name: 'طقم رياضي',
    subtitle: 'قميص التحدي واللياقة اليومية',
    emoji: '🏃',
    accent: Color(0xFF159A72),
    unlockLevel: 2,
    pointsCost: 90,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.explorer,
    name: 'معطف المستكشف',
    subtitle: 'سترة المغامرات والرحلات',
    emoji: '🧭',
    accent: Color(0xFFA67B44),
    unlockLevel: 3,
    pointsCost: 130,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.thobe,
    name: 'بشت الأمير',
    subtitle: 'ثوب أبيض وبشت فاخر مطرّز بالذهب',
    emoji: '👑',
    accent: Color(0xFF3E2A1E),
    unlockLevel: 4,
    pointsCost: 180,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.knight,
    name: 'درع الفارس',
    subtitle: 'درع فضي لامع بشارة الشجاعة',
    emoji: '🛡️',
    accent: Color(0xFF607D8B),
    unlockLevel: 5,
    pointsCost: 220,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.ninja,
    name: 'زي النينجا',
    subtitle: 'زي التخفي الليلي مع وشاح قرمزي',
    emoji: '🥷',
    accent: Color(0xFF263238),
    unlockLevel: 5,
    pointsCost: 240,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.astronaut,
    name: 'بدلة الفضاء',
    subtitle: 'بدلة رواد الفضاء مع وحدة التحكم',
    emoji: '🚀',
    accent: Color(0xFF2F80ED),
    unlockLevel: 6,
    pointsCost: 300,
  ),
  // 3D-only outfits (shells inside the fox GLB; the 2D mascot shows the
  // original look). Names, levels and prices are proposals, see QA notes.
  FanakCostumeMeta(
    costume: FanakCostume.chef,
    name: 'زي الشيف',
    subtitle: 'قبعة شيف وسترة بيضاء للمطبخ',
    emoji: '👨‍🍳',
    accent: Color(0xFFF5F5F0),
    unlockLevel: 3,
    pointsCost: 320,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.construction,
    name: 'زي عامل البناء',
    subtitle: 'خوذة وسترة عاكسة لورشة البناء',
    emoji: '👷',
    accent: Color(0xFFF59E0B),
    unlockLevel: 4,
    pointsCost: 340,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.sailor,
    name: 'زي البحّار',
    subtitle: 'قميص بحّار بخطوط وقبعة',
    emoji: '⚓',
    accent: Color(0xFF1E5AA8),
    unlockLevel: 5,
    pointsCost: 420,
  ),
  FanakCostumeMeta(
    costume: FanakCostume.graduation,
    name: 'ثوب التخرّج',
    subtitle: 'ثوب وقبعة التخرّج',
    emoji: '🎓',
    accent: Color(0xFF263238),
    unlockLevel: 6,
    pointsCost: 600,
  ),
];

const kFanakAccessories = <FanakAccessoryMeta>[
  // Headwear
  FanakAccessoryMeta(
    id: 'party_hat',
    name: 'قبعة الاحتفال',
    subtitle: 'قبعة ملوّنة لكل إنجاز جديد',
    emoji: '🥳',
    slot: FanakAccessorySlot.headwear,
    accent: Color(0xFFE95C78),
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakAccessoryMeta(
    id: 'tarboosh',
    name: 'طربوش تراثي',
    subtitle: 'طربوش أحمر كلاسيكي بشرابة ذهبية',
    emoji: '🎩',
    slot: FanakAccessorySlot.headwear,
    accent: Color(0xFFB71C1C),
    unlockLevel: 2,
    pointsCost: 80,
  ),
  FanakAccessoryMeta(
    id: 'flower_crown',
    name: 'إكليل الزهور',
    subtitle: 'تاج ربيعي من الأزهار والأوراق',
    emoji: '🌸',
    slot: FanakAccessorySlot.headwear,
    accent: Color(0xFFEC407A),
    unlockLevel: 2,
    pointsCost: 70,
  ),
  FanakAccessoryMeta(
    id: 'aviator_goggles',
    name: 'نظارة الطيار',
    subtitle: 'نظارة مغامرين جلدية فوق الجبين',
    emoji: '🥽',
    slot: FanakAccessorySlot.headwear,
    accent: Color(0xFF8D5B32),
    unlockLevel: 2,
    pointsCost: 90,
  ),
  FanakAccessoryMeta(
    id: 'wizard_hat',
    name: 'قبعة الساحر',
    subtitle: 'قبعة بنفسجية مرصّعة بالنجوم',
    emoji: '🧙',
    slot: FanakAccessorySlot.headwear,
    accent: Color(0xFF6A3EA1),
    unlockLevel: 3,
    pointsCost: 110,
  ),
  FanakAccessoryMeta(
    id: 'star_halo',
    name: 'هالة النجوم',
    subtitle: 'هالة ذهبية متلألئة فوق الرأس',
    emoji: '😇',
    slot: FanakAccessorySlot.headwear,
    accent: Color(0xFFF5B727),
    unlockLevel: 4,
    pointsCost: 150,
  ),
  FanakAccessoryMeta(
    id: 'knight_visor',
    name: 'خوذة الفارس',
    subtitle: 'خوذة معدنية بريشة حمراء شامخة',
    emoji: '⚔️',
    slot: FanakAccessorySlot.headwear,
    accent: Color(0xFF546E7A),
    unlockLevel: 5,
    pointsCost: 180,
  ),

  // Eyewear
  FanakAccessoryMeta(
    id: 'round_glasses',
    name: 'نظارة القراءة',
    subtitle: 'إطار ذهبي أنيق لمحبي المعرفة',
    emoji: '🤓',
    slot: FanakAccessorySlot.eyewear,
    accent: Color(0xFFD49B35),
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakAccessoryMeta(
    id: 'heart_glasses',
    name: 'نظارة القلوب',
    subtitle: 'نظارة مرحة بعدسات وردية',
    emoji: '😍',
    slot: FanakAccessorySlot.eyewear,
    accent: Color(0xFFE91E63),
    unlockLevel: 2,
    pointsCost: 80,
  ),
  FanakAccessoryMeta(
    id: 'monocle',
    name: 'عدسة المحقق',
    subtitle: 'عدسة كلاسيكية بسلسلة ذهبية',
    emoji: '🧐',
    slot: FanakAccessorySlot.eyewear,
    accent: Color(0xFFC48A1E),
    unlockLevel: 3,
    pointsCost: 110,
  ),
  FanakAccessoryMeta(
    id: 'cyber_visor',
    name: 'نظارة المستقبل',
    subtitle: 'قناع ضوئي بتوهج أزرق سماوي',
    emoji: '🤖',
    slot: FanakAccessorySlot.eyewear,
    accent: Color(0xFF00BCD4),
    unlockLevel: 4,
    pointsCost: 160,
  ),

  // Handheld / Props
  FanakAccessoryMeta(
    id: 'lantern',
    name: 'فانوس مضيء',
    subtitle: 'فانوس دافئ يضيء طريقك',
    emoji: '🏮',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFFF39C12),
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakAccessoryMeta(
    id: 'coffee_cup',
    name: 'كوب القهوة',
    subtitle: 'مشروب دافئ لبداية يوم نشيط',
    emoji: '☕',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFF6D4C41),
    unlockLevel: 2,
    pointsCost: 60,
  ),
  FanakAccessoryMeta(
    id: 'book',
    name: 'كتاب الحكمة',
    subtitle: 'كتاب زمردي بمشبك ذهبي',
    emoji: '📘',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFF0E6B53),
    unlockLevel: 2,
    pointsCost: 70,
  ),
  FanakAccessoryMeta(
    id: 'balloon',
    name: 'بالون الحفلة',
    subtitle: 'بالون يطفو بجانب فنك',
    emoji: '🎈',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFFEF5350),
    unlockLevel: 2,
    pointsCost: 80,
  ),
  FanakAccessoryMeta(
    id: 'soccer_ball',
    name: 'كرة القدم',
    subtitle: 'رفيق التمارين والنشاط',
    emoji: '⚽',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFF2E7D32),
    unlockLevel: 3,
    pointsCost: 90,
  ),
  FanakAccessoryMeta(
    id: 'camera',
    name: 'كاميرا الاستكشاف',
    subtitle: 'لتوثيق أجمل اللحظات اليومية',
    emoji: '📷',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFF455A64),
    unlockLevel: 3,
    pointsCost: 120,
  ),
  FanakAccessoryMeta(
    id: 'magic_wand',
    name: 'العصا السحرية',
    subtitle: 'نجمة ذهبية تطلق شرارات السحر',
    emoji: '🪄',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFFAB47BC),
    unlockLevel: 4,
    pointsCost: 140,
  ),
  FanakAccessoryMeta(
    id: 'knight_sword',
    name: 'سيف البطل',
    subtitle: 'سيف لامع بمقبض ذهبي',
    emoji: '🗡️',
    slot: FanakAccessorySlot.handheld,
    accent: Color(0xFF5C6BC0),
    unlockLevel: 5,
    pointsCost: 190,
  ),

  // Auras & Companions
  FanakAccessoryMeta(
    id: 'aura_sparkles',
    name: 'شرارات ذهبية',
    subtitle: 'نجوم متلألئة تحيط بفنك',
    emoji: '✨',
    slot: FanakAccessorySlot.aura,
    accent: Color(0xFFF5B727),
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakAccessoryMeta(
    id: 'aura_hearts',
    name: 'قلوب طائرة',
    subtitle: 'هالة من المحبة والتشجيع',
    emoji: '💖',
    slot: FanakAccessorySlot.aura,
    accent: Color(0xFFEC407A),
    unlockLevel: 2,
    pointsCost: 80,
  ),
  FanakAccessoryMeta(
    id: 'aura_music',
    name: 'نوتات موسيقية',
    subtitle: 'أنغام مبهجة تتمايل مع الرقصات',
    emoji: '🎶',
    slot: FanakAccessorySlot.aura,
    accent: Color(0xFF7E57C2),
    unlockLevel: 3,
    pointsCost: 100,
  ),
  FanakAccessoryMeta(
    id: 'companion_butterfly',
    name: 'فراشة مرافقة',
    subtitle: 'فراشة لطيفة تحلّق قرب أذن فنك',
    emoji: '🦋',
    slot: FanakAccessorySlot.aura,
    accent: Color(0xFF29B6F6),
    unlockLevel: 3,
    pointsCost: 120,
  ),
  FanakAccessoryMeta(
    id: 'aura_rainbow',
    name: 'غيمة وقوس قزح',
    subtitle: 'قوس ألوان وغيمة حالمة بالخلفية',
    emoji: '🌈',
    slot: FanakAccessorySlot.aura,
    accent: Color(0xFF26A69A),
    unlockLevel: 4,
    pointsCost: 160,
  ),
];

const kFanakStages = <FanakStageMeta>[
  FanakStageMeta(
    theme: FanakStageTheme.mint,
    name: 'واحة الزمرد',
    subtitle: 'أجواء خضراء هادئة وأوراق ناعمة',
    emoji: '🌿',
    colors: [Color(0xFF0A4D3C), Color(0xFF127A5D), Color(0xFF24A87F)],
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakStageMeta(
    theme: FanakStageTheme.desert,
    name: 'غروب الصحراء',
    subtitle: 'كثبان دافئة وألوان الغسق الذهبي',
    emoji: '🏜️',
    colors: [Color(0xFF6B3410), Color(0xFFC26D27), Color(0xFFF2B35E)],
    unlockLevel: 1,
    pointsCost: 0,
    free: true,
  ),
  FanakStageMeta(
    theme: FanakStageTheme.sky,
    name: 'سماء الغيوم',
    subtitle: 'سماء صافية وغيوم بيضاء مبهجة',
    emoji: '☁️',
    colors: [Color(0xFF2474B5), Color(0xFF56ADEA), Color(0xFF9CD9F9)],
    unlockLevel: 2,
    pointsCost: 80,
  ),
  FanakStageMeta(
    theme: FanakStageTheme.night,
    name: 'ليلة النجوم',
    subtitle: 'سماء مرصعة بالنجوم وهلال مضيء',
    emoji: '🌌',
    colors: [Color(0xFF0B132B), Color(0xFF1C2541), Color(0xFF3A506B)],
    unlockLevel: 3,
    pointsCost: 120,
  ),
  FanakStageMeta(
    theme: FanakStageTheme.party,
    name: 'مسرح الاحتفال',
    subtitle: 'أضواء المسرح وزينة الفرح',
    emoji: '🎉',
    colors: [Color(0xFF3E1854), Color(0xFF7B2869), Color(0xFFC85C8E)],
    unlockLevel: 4,
    pointsCost: 160,
  ),
];

/// Persistent store for Fanak's outfits, dances, extra accessories, and stage theme.
class FanakWardrobe extends ChangeNotifier {
  FanakWardrobe._();
  static final FanakWardrobe instance = FanakWardrobe._();

  static const _costumeKey = 'fanak_wardrobe_costume_v1';
  static const _danceKey = 'fanak_wardrobe_dance_v1';
  static const _stageKey = 'fanak_wardrobe_stage_v1';
  static const _accKey = 'fanak_wardrobe_acc_v1';
  static const _boughtKey = 'fanak_wardrobe_bought_v1';

  FanakCostume costume = FanakCostume.none;
  FanakDance dance = FanakDance.idle;
  FanakStageTheme stage = FanakStageTheme.mint;
  final Set<String> equippedAccessories = {};
  final Set<String> boughtIds = {};
  bool _loaded = false;

  bool isItemUnlocked({
    required String id,
    required int unlockLevel,
    required bool free,
    required int currentLevel,
  }) {
    if (free) return true;
    if (currentLevel >= unlockLevel) return true;
    return boughtIds.contains(id);
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cName = prefs.getString(_costumeKey);
      if (cName != null) {
        costume = FanakCostume.values.firstWhere(
          (e) => e.name == cName,
          orElse: () => FanakCostume.none,
        );
      }
      final dName = prefs.getString(_danceKey);
      if (dName != null) {
        dance = FanakDance.values.firstWhere(
          (e) => e.name == dName,
          orElse: () => FanakDance.idle,
        );
      }
      final sName = prefs.getString(_stageKey);
      if (sName != null) {
        stage = FanakStageTheme.values.firstWhere(
          (e) => e.name == sName,
          orElse: () => FanakStageTheme.mint,
        );
      }
      equippedAccessories
        ..clear()
        ..addAll(prefs.getStringList(_accKey) ?? const []);
      boughtIds
        ..clear()
        ..addAll(prefs.getStringList(_boughtKey) ?? const []);
      _loaded = true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_costumeKey, costume.name);
      await prefs.setString(_danceKey, dance.name);
      await prefs.setString(_stageKey, stage.name);
      await prefs.setStringList(_accKey, equippedAccessories.toList());
      await prefs.setStringList(_boughtKey, boughtIds.toList());
    } catch (_) {}
  }

  Future<void> setCostume(FanakCostume value) async {
    costume = value;
    notifyListeners();
    await _save();
  }

  Future<void> setDance(FanakDance value) async {
    dance = value;
    notifyListeners();
    await _save();
  }

  Future<void> setStage(FanakStageTheme value) async {
    stage = value;
    notifyListeners();
    await _save();
  }

  Future<void> toggleAccessory(String id) async {
    if (!equippedAccessories.remove(id)) {
      final meta = kFanakAccessories.where((e) => e.id == id).firstOrNull;
      if (meta != null) {
        // Keep one active item per slot for headwear, eyewear, and handheld;
        // auras can be combined freely.
        if (meta.slot != FanakAccessorySlot.aura) {
          equippedAccessories.removeWhere(
            (existing) => kFanakAccessories.any(
              (m) => m.id == existing && m.slot == meta.slot,
            ),
          );
        }
      }
      equippedAccessories.add(id);
    }
    notifyListeners();
    await _save();
  }

  Future<void> applyPreview({
    FanakCostume? previewCostume,
    FanakDance? previewDance,
    FanakStageTheme? previewStage,
    Set<String>? previewAccessories,
  }) async {
    if (previewCostume != null) costume = previewCostume;
    if (previewDance != null) dance = previewDance;
    if (previewStage != null) stage = previewStage;
    if (previewAccessories != null) {
      equippedAccessories
        ..clear()
        ..addAll(previewAccessories);
    }
    notifyListeners();
    await _save();
  }

  Future<bool> buyItem(String id, int cost, GamePoints points) async {
    await load();
    if (boughtIds.contains(id)) return true;
    if (cost <= 0) {
      boughtIds.add(id);
      notifyListeners();
      await _save();
      return true;
    }
    if (!await GameCoins.shared.spend(cost)) return false;
    boughtIds.add(id);
    notifyListeners();
    await _save();
    return true;
  }
}
