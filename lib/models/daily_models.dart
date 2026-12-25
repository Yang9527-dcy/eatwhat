/// Plain, serialisable data for 日尝. No Flutter imports: the same models are
/// used by the UI, persistence and unit tests.
library;

const int kDishColorCount = 12;
const int kMaxWheelDishes = 128;
const int kMaxDishLibrary = 128;
const int kMinDishesPerKind = 2;
const int kMaxDishNameRunes = 8;

enum DishKind {
  meal('meal', '正餐'),
  dessert('dessert', '甜点');

  const DishKind(this.id, this.label);
  final String id;
  final String label;

  static DishKind fromId(Object? id) =>
      id == 'dessert' ? DishKind.dessert : DishKind.meal;
}

enum WheelMode {
  meal('meal', '正餐'),
  dessert('dessert', '甜点'),
  mixed('mixed', '混合');

  const WheelMode(this.id, this.label);
  final String id;
  final String label;

  bool accepts(DishKind kind) {
    return this == WheelMode.mixed ||
        (this == WheelMode.meal && kind == DishKind.meal) ||
        (this == WheelMode.dessert && kind == DishKind.dessert);
  }

  static WheelMode fromId(Object? id) {
    for (final mode in WheelMode.values) {
      if (mode.id == id) return mode;
    }
    return WheelMode.mixed;
  }
}

/// Three seed colours extracted from a wallpaper. The theme turns these into
/// glass tint, accent buttons, dock selection and ambient light for the current
/// day/night mode, so changing the wallpaper re-colours the whole interface.
class WallpaperTone {
  const WallpaperTone({
    required this.baseColor,
    required this.accentColor,
    required this.secondaryColor,
  });

  final int baseColor;
  final int accentColor;
  final int secondaryColor;

  Map<String, dynamic> toJson() => {
    'base': baseColor,
    'accent': accentColor,
    'secondary': secondaryColor,
  };

  static WallpaperTone? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final base = raw['base'];
    final accent = raw['accent'];
    final secondary = raw['secondary'];
    if (base is! num || accent is! num || secondary is! num) return null;
    return WallpaperTone(
      baseColor: base.toInt(),
      accentColor: accent.toInt(),
      secondaryColor: secondary.toInt(),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is WallpaperTone &&
        other.baseColor == baseColor &&
        other.accentColor == accentColor &&
        other.secondaryColor == secondaryColor;
  }

  @override
  int get hashCode => Object.hash(baseColor, accentColor, secondaryColor);
}

class DiaryEntry {
  const DiaryEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.mood,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String content;
  final String mood;
  final DateTime createdAt;
  final DateTime updatedAt;

  DiaryEntry copyWith({
    String? title,
    String? content,
    String? mood,
    DateTime? updatedAt,
  }) {
    return DiaryEntry(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      mood: mood ?? this.mood,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'mood': mood,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  static DiaryEntry? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final title = raw['title'];
    final content = raw['content'];
    final createdAt = DateTime.tryParse('${raw['createdAt']}');
    final updatedAt = DateTime.tryParse('${raw['updatedAt']}');
    if (id is! String ||
        title is! String ||
        content is! String ||
        createdAt == null) {
      return null;
    }
    return DiaryEntry(
      id: id,
      title: title,
      content: content,
      mood: raw['mood'] is String ? raw['mood'] as String : 'calm',
      createdAt: createdAt,
      updatedAt: updatedAt ?? createdAt,
    );
  }
}

class Dish {
  const Dish({
    required this.id,
    required this.name,
    required this.colorIndex,
    required this.isDefault,
    required this.enabled,
    this.kind = DishKind.meal,
  });

  final String id;
  final String name;
  final int colorIndex;
  final bool isDefault;
  final bool enabled;
  final DishKind kind;

  /// The single-character seal painted on the wheel and meal stamps.
  String get glyph =>
      name.isEmpty ? '味' : String.fromCharCode(name.runes.first);

  Dish copyWith({
    String? name,
    int? colorIndex,
    bool? enabled,
    DishKind? kind,
  }) {
    return Dish(
      id: id,
      name: name ?? this.name,
      colorIndex: colorIndex ?? this.colorIndex,
      isDefault: isDefault,
      enabled: enabled ?? this.enabled,
      kind: kind ?? this.kind,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'colorIndex': colorIndex,
    'isDefault': isDefault,
    'enabled': enabled,
    'kind': kind.id,
  };

  static Dish? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || name is! String || name.trim().isEmpty) return null;
    return Dish(
      id: id,
      name: name.trim(),
      colorIndex:
          ((raw['colorIndex'] is num ? (raw['colorIndex'] as num).toInt() : 0) %
                  kDishColorCount +
              kDishColorCount) %
          kDishColorCount,
      isDefault: raw['isDefault'] == true,
      enabled: raw['enabled'] != false,
      kind: DishKind.fromId(raw['kind']),
    );
  }
}

enum MealPeriod {
  breakfast('breakfast', '早餐'),
  lunch('lunch', '午餐'),
  tea('tea', '下午茶'),
  dinner('dinner', '晚餐'),
  lateNight('late_night', '夜宵');

  const MealPeriod(this.id, this.label);
  final String id;
  final String label;

  static MealPeriod fromId(String? id) {
    for (final p in MealPeriod.values) {
      if (p.id == id) return p;
    }
    return MealPeriod.lunch;
  }
}

class MealRecord {
  const MealRecord({
    required this.id,
    required this.dateKey,
    required this.dishName,
    required this.colorIndex,
    required this.period,
    required this.createdAt,
    required this.source,
    this.kind = DishKind.meal,
  });

  final String id;
  final String dateKey;
  final String dishName;
  final int colorIndex;
  final MealPeriod period;
  final DateTime createdAt;
  final String source; // 'wheel' | 'manual'
  final DishKind kind;

  String get glyph =>
      dishName.isEmpty ? '味' : String.fromCharCode(dishName.runes.first);

  Map<String, dynamic> toJson() => {
    'id': id,
    'dateKey': dateKey,
    'dishName': dishName,
    'colorIndex': colorIndex,
    'period': period.id,
    'createdAt': createdAt.toIso8601String(),
    'source': source,
    'kind': kind.id,
  };

  static MealRecord? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final dateKey = raw['dateKey'];
    final dishName = raw['dishName'];
    final createdAt = DateTime.tryParse('${raw['createdAt']}');
    if (id is! String ||
        dateKey is! String ||
        dishName is! String ||
        createdAt == null) {
      return null;
    }
    return MealRecord(
      id: id,
      dateKey: dateKey,
      dishName: dishName,
      colorIndex:
          ((raw['colorIndex'] is num ? (raw['colorIndex'] as num).toInt() : 0) %
                  kDishColorCount +
              kDishColorCount) %
          kDishColorCount,
      period: MealPeriod.fromId(
        raw['period'] is String ? raw['period'] as String : null,
      ),
      createdAt: createdAt,
      source: raw['source'] is String ? raw['source'] as String : 'manual',
      kind: DishKind.fromId(raw['kind']),
    );
  }
}

class BackgroundPreset {
  const BackgroundPreset({
    required this.id,
    required this.name,
    required this.dayAsset,
    required this.nightAsset,
    required this.dayTone,
    required this.nightTone,
  });

  final String id;
  final String name;
  final String dayAsset;
  final String nightAsset;
  final WallpaperTone dayTone;
  final WallpaperTone nightTone;

  String assetFor({required bool night}) => night ? nightAsset : dayAsset;
  WallpaperTone toneFor({required bool night}) => night ? nightTone : dayTone;
}

const String kCustomBackgroundId = 'custom';
const String kDefaultBackgroundId = 'chrome';

// 字场 · gallery paper, vermilion and ink.
const WallpaperTone kEditorialDayTone = WallpaperTone(
  baseColor: 0xFFE8DDCB,
  accentColor: 0xFFE4472C,
  secondaryColor: 0xFF52658C,
);
const WallpaperTone kEditorialNightTone = WallpaperTone(
  baseColor: 0xFF19171C,
  accentColor: 0xFFFF6745,
  secondaryColor: 0xFF8FA3CE,
);

// 液铬 · pearlescent day studio / ultraviolet night studio.
const WallpaperTone kChromeDayTone = WallpaperTone(
  baseColor: 0xFFD5D8EC,
  accentColor: 0xFF4B5DEB,
  secondaryColor: 0xFF1A9CA8,
);
const WallpaperTone kChromeNightTone = WallpaperTone(
  baseColor: 0xFF111426,
  accentColor: 0xFF8F9FFF,
  secondaryColor: 0xFF49D8EC,
);

// 朱盘 · ivory, vermilion and International Klein Blue.
const WallpaperTone kConstructDayTone = WallpaperTone(
  baseColor: 0xFFE8DECD,
  accentColor: 0xFFED4A28,
  secondaryColor: 0xFF2042D4,
);
const WallpaperTone kConstructNightTone = WallpaperTone(
  baseColor: 0xFF12151E,
  accentColor: 0xFFFF6038,
  secondaryColor: 0xFF587AFF,
);

// 酸环 · acid chartreuse and near-black.
const WallpaperTone kAcidDayTone = WallpaperTone(
  baseColor: 0xFFB2E84B,
  accentColor: 0xFF61751A,
  secondaryColor: 0xFF2A4BCB,
);
const WallpaperTone kAcidNightTone = WallpaperTone(
  baseColor: 0xFF0C110D,
  accentColor: 0xFFC8FF3D,
  secondaryColor: 0xFF8E80FF,
);

// 棋盘 · warm paper drape / midnight ink drape with a single signal red.
const WallpaperTone kDrapeDayTone = WallpaperTone(
  baseColor: 0xFFE9DFCC,
  accentColor: 0xFFED4A2E,
  secondaryColor: 0xFF52658A,
);
const WallpaperTone kDrapeNightTone = WallpaperTone(
  baseColor: 0xFF111018,
  accentColor: 0xFFFF5A37,
  secondaryColor: 0xFF989DC2,
);

// 玄石 · raw limestone with oxidised copper / basalt with ember light.
const WallpaperTone kMonolithDayTone = WallpaperTone(
  baseColor: 0xFFD2C9BC,
  accentColor: 0xFFA15F43,
  secondaryColor: 0xFF586C87,
);
const WallpaperTone kMonolithNightTone = WallpaperTone(
  baseColor: 0xFF12161F,
  accentColor: 0xFFF0A35D,
  secondaryColor: 0xFF82A8D8,
);

const WallpaperTone kDefaultTone = kChromeDayTone;

const List<BackgroundPreset> kBackgroundPresets = [
  BackgroundPreset(
    id: 'chrome',
    name: '液铬',
    dayAsset: 'assets/wallpapers/chrome_day.webp',
    nightAsset: 'assets/wallpapers/chrome_night.webp',
    dayTone: kChromeDayTone,
    nightTone: kChromeNightTone,
  ),
  BackgroundPreset(
    id: 'editorial',
    name: '字场',
    dayAsset: 'assets/wallpapers/editorial_day.webp',
    nightAsset: 'assets/wallpapers/editorial_night.webp',
    dayTone: kEditorialDayTone,
    nightTone: kEditorialNightTone,
  ),
  BackgroundPreset(
    id: 'construct',
    name: '朱盘',
    dayAsset: 'assets/wallpapers/construct_day.webp',
    nightAsset: 'assets/wallpapers/construct_night.webp',
    dayTone: kConstructDayTone,
    nightTone: kConstructNightTone,
  ),
  BackgroundPreset(
    id: 'acid',
    name: '酸环',
    dayAsset: 'assets/wallpapers/acid_day.webp',
    nightAsset: 'assets/wallpapers/acid_night.webp',
    dayTone: kAcidDayTone,
    nightTone: kAcidNightTone,
  ),
  BackgroundPreset(
    id: 'drape',
    name: '棋盘',
    dayAsset: 'assets/wallpapers/drape_day.webp',
    nightAsset: 'assets/wallpapers/drape_night.webp',
    dayTone: kDrapeDayTone,
    nightTone: kDrapeNightTone,
  ),
  BackgroundPreset(
    id: 'monolith',
    name: '玄石',
    dayAsset: 'assets/wallpapers/monolith_day.webp',
    nightAsset: 'assets/wallpapers/monolith_night.webp',
    dayTone: kMonolithDayTone,
    nightTone: kMonolithNightTone,
  ),
];

/// Ten starter dishes (six meals + four desserts), interleaved so the mixed
/// wheel always looks lively. Custom dishes are appended by the controller.
const List<Dish> kDefaultDishes = [
  Dish(
    id: 'default-noodles',
    name: '番茄牛腩面',
    colorIndex: 0,
    isDefault: true,
    enabled: true,
  ),
  Dish(
    id: 'default-basque',
    name: '抹茶巴斯克',
    colorIndex: 3,
    isDefault: true,
    enabled: true,
    kind: DishKind.dessert,
  ),
  Dish(
    id: 'default-rice',
    name: '照烧鸡腿饭',
    colorIndex: 2,
    isDefault: true,
    enabled: true,
  ),
  Dish(
    id: 'default-milktea',
    name: '珍珠奶茶',
    colorIndex: 11,
    isDefault: true,
    enabled: true,
    kind: DishKind.dessert,
  ),
  Dish(
    id: 'default-wonton',
    name: '鲜肉小馄饨',
    colorIndex: 9,
    isDefault: true,
    enabled: true,
  ),
  Dish(
    id: 'default-cake',
    name: '草莓蛋糕',
    colorIndex: 10,
    isDefault: true,
    enabled: true,
    kind: DishKind.dessert,
  ),
  Dish(
    id: 'default-salad',
    name: '牛油果沙拉',
    colorIndex: 4,
    isDefault: true,
    enabled: true,
  ),
  Dish(
    id: 'default-pancake',
    name: '芒果班戟',
    colorIndex: 1,
    isDefault: true,
    enabled: true,
    kind: DishKind.dessert,
  ),
  Dish(
    id: 'default-sushi',
    name: '寿司拼盘',
    colorIndex: 5,
    isDefault: true,
    enabled: true,
  ),
  Dish(
    id: 'default-hotpot',
    name: '麻辣香锅',
    colorIndex: 8,
    isDefault: true,
    enabled: true,
  ),
];
