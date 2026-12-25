import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/daily_models.dart';
import '../services/background_image_picker.dart';
import '../services/daily_storage.dart';
import '../services/wallpaper_tone_analyzer.dart';
import 'date_helpers.dart';

typedef ToneAnalyzer = Future<WallpaperTone?> Function(String path);

class DailyException implements Exception {
  const DailyException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Single source of truth for 日尝: diary, dish library, meal records, wheel
/// mode, theme and wallpaper preference. State is local-first and persisted as
/// one small JSON document after every mutation.
class DailyController extends ChangeNotifier {
  DailyController({
    required this._storage,
    BackgroundImagePicker? picker,
    DateTime Function()? clock,
    ToneAnalyzer? toneAnalyzer,
  }) : _picker = picker ?? const PlatformBackgroundImagePicker(),
       _clock = clock ?? DateTime.now,
       _toneAnalyzer = toneAnalyzer ?? WallpaperToneAnalyzer.analyzeFile;

  static const int schemaVersion = 2;

  final DailyStorage _storage;
  final BackgroundImagePicker _picker;
  final DateTime Function() _clock;
  final ToneAnalyzer _toneAnalyzer;

  final ValueNotifier<double> spinEnergy = ValueNotifier<double>(0);

  bool _loaded = false;
  bool _isNight = false;
  String _backgroundId = kDefaultBackgroundId;
  String? _customBackgroundPath;
  WallpaperTone? _customTone;
  WheelMode _wheelMode = WheelMode.mixed;
  List<DiaryEntry> _entries = [];
  List<Dish> _dishes = List<Dish>.of(kDefaultDishes);
  List<MealRecord> _meals = [];
  int _idCounter = 0;

  bool get isLoaded => _loaded;
  bool get isNight => _isNight;
  String get backgroundId => _backgroundId;
  String? get customBackgroundPath => _customBackgroundPath;
  WallpaperTone? get customTone => _customTone;
  WheelMode get wheelMode => _wheelMode;
  List<DiaryEntry> get entries => List.unmodifiable(_entries);
  List<Dish> get dishes => List.unmodifiable(_dishes);
  List<MealRecord> get meals => List.unmodifiable(_meals);
  DateTime get now => _clock();
  String get todayKey => dateKey(_clock());

  /// Enabled dishes visible in the currently selected wheel mode.
  List<Dish> get wheelDishes => _dishes
      .where((d) => d.enabled && _wheelMode.accepts(d.kind))
      .toList(growable: false);
  int get enabledDishCount => _dishes.where((d) => d.enabled).length;
  int enabledCountOf(DishKind kind) =>
      _dishes.where((d) => d.enabled && d.kind == kind).length;

  /// Tone seeds for the wallpaper currently on screen. Built-in art has a
  /// curated day/night tone; a custom photo contributes its extracted tones.
  WallpaperTone get activeTone {
    if (_backgroundId == kCustomBackgroundId) {
      return _customTone ?? kDefaultTone;
    }
    return activePreset.toneFor(night: _isNight);
  }

  List<MealRecord> get todayMeals {
    final key = todayKey;
    final list = _meals.where((m) => m.dateKey == key).toList()
      ..sort((a, b) {
        final p = a.period.index.compareTo(b.period.index);
        return p != 0 ? p : a.createdAt.compareTo(b.createdAt);
      });
    return list;
  }

  BackgroundPreset get activePreset {
    for (final p in kBackgroundPresets) {
      if (p.id == _backgroundId) return p;
    }
    return kBackgroundPresets.first;
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final raw = await _storage.readState();
      if (raw != null && raw.trim().isNotEmpty) {
        await _restore(jsonDecode(raw));
      }
    } catch (error) {
      debugPrint('日尝：读取本地数据失败，将使用初始状态。$error');
      _applyDefaults();
    }
    _loaded = true;
    notifyListeners();
  }

  void _applyDefaults() {
    _isNight = false;
    _backgroundId = kDefaultBackgroundId;
    _customBackgroundPath = null;
    _customTone = null;
    _wheelMode = WheelMode.mixed;
    _entries = [];
    _dishes = List<Dish>.of(kDefaultDishes);
    _meals = [];
  }

  Future<void> _restore(Map<String, dynamic> map) async {
    _isNight = map['theme'] == 'night';
    _wheelMode = WheelMode.fromId(map['wheelMode']);
    _customBackgroundPath = map['customBackgroundPath'] is String
        ? map['customBackgroundPath'] as String
        : null;
    _customTone = WallpaperTone.tryParse(map['customTone']);
    if (_customBackgroundPath != null &&
        !await _storage.exists(_customBackgroundPath!)) {
      _customBackgroundPath = null;
      _customTone = null;
    } else if (_customBackgroundPath != null && _customTone == null) {
      _customTone = await _toneAnalyzer(_customBackgroundPath!) ?? kDefaultTone;
    }
    final savedBackground = map['backgroundId'];
    if (savedBackground == kCustomBackgroundId &&
        _customBackgroundPath != null) {
      _backgroundId = kCustomBackgroundId;
    } else if (kBackgroundPresets.any((p) => p.id == savedBackground)) {
      _backgroundId = savedBackground as String;
    } else {
      _backgroundId = kDefaultBackgroundId;
    }

    _entries = [];
    final entriesRaw = map['entries'];
    if (entriesRaw is List) {
      for (final item in entriesRaw) {
        final parsed = DiaryEntry.tryParse(item);
        if (parsed != null) _entries.add(parsed);
      }
    }
    _entries.sort((a, b) {
      final c = b.createdAt.compareTo(a.createdAt);
      return c != 0 ? c : b.updatedAt.compareTo(a.updatedAt);
    });

    _dishes = [];
    final dishesRaw = map['dishes'];
    if (dishesRaw is List) {
      for (final item in dishesRaw) {
        final parsed = Dish.tryParse(item);
        if (parsed != null) _dishes.add(parsed);
      }
    }
    if (_dishes.isEmpty) _dishes = List<Dish>.of(kDefaultDishes);
    final savedSchema = map['schemaVersion'] is num
        ? (map['schemaVersion'] as num).toInt()
        : 1;
    if (savedSchema < schemaVersion) {
      // v1 only had meal dishes and a few retired starters. Drop retired
      // starters and merge the new desserts while keeping every custom dish.
      final defaultIds = kDefaultDishes.map((d) => d.id).toSet();
      _dishes.removeWhere((d) => d.isDefault && !defaultIds.contains(d.id));
      for (final starter in kDefaultDishes) {
        if (!_dishes.any((d) => d.id == starter.id)) _dishes.add(starter);
      }
    }
    // Each kind keeps at least two enabled dishes so every wheel mode is ready.
    for (final kind in DishKind.values) {
      var enabled = _dishes.where((d) => d.kind == kind && d.enabled).length;
      if (enabled < kMinDishesPerKind) {
        _dishes = _dishes.map((d) {
          if (d.kind == kind && !d.enabled && enabled < kMinDishesPerKind) {
            enabled++;
            return d.copyWith(enabled: true);
          }
          return d;
        }).toList();
      }
    }
    // A library that grew beyond the wheel limit is trimmed from the end.
    if (enabledDishCount > kMaxWheelDishes) {
      var extra = enabledDishCount - kMaxWheelDishes;
      for (var i = _dishes.length - 1; i >= 0 && extra > 0; i--) {
        final d = _dishes[i];
        if (d.enabled && enabledCountOf(d.kind) > kMinDishesPerKind) {
          _dishes[i] = d.copyWith(enabled: false);
          extra--;
        }
      }
    }

    _meals = [];
    final mealsRaw = map['meals'];
    if (mealsRaw is List) {
      for (final item in mealsRaw) {
        final parsed = MealRecord.tryParse(item);
        if (parsed != null) _meals.add(parsed);
      }
    }
  }

  String _newId(String prefix) {
    _idCounter++;
    return '${prefix}_${_clock().microsecondsSinceEpoch}_$_idCounter';
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'theme': _isNight ? 'night' : 'day',
    'backgroundId': _backgroundId,
    'customBackgroundPath': _customBackgroundPath,
    'customTone': _customTone?.toJson(),
    'wheelMode': _wheelMode.id,
    'entries': _entries.map((e) => e.toJson()).toList(),
    'dishes': _dishes.map((d) => d.toJson()).toList(),
    'meals': _meals.map((m) => m.toJson()).toList(),
  };

  Future<void> _persist() async {
    try {
      await _storage.writeState(jsonEncode(toJson()));
    } catch (error) {
      debugPrint('日尝：保存本地数据失败。$error');
    }
  }

  // ------------------------------------------------------------------ theme
  void setNight(bool night) {
    if (_isNight == night) return;
    _isNight = night;
    notifyListeners();
    unawaited(_persist());
  }

  void toggleTheme() => setNight(!_isNight);

  void setWheelMode(WheelMode mode) {
    if (_wheelMode == mode) return;
    _wheelMode = mode;
    notifyListeners();
    unawaited(_persist());
  }

  // -------------------------------------------------------------- wallpaper
  void selectBackground(String id) {
    if (id == _backgroundId) return;
    final valid = id == kCustomBackgroundId
        ? _customBackgroundPath != null
        : kBackgroundPresets.any((p) => p.id == id);
    if (!valid) return;
    _backgroundId = id;
    notifyListeners();
    unawaited(_persist());
  }

  /// Opens the system picker. Returns true only when a new wallpaper was
  /// imported and applied; null/cancel leaves the current backdrop untouched.
  Future<bool> chooseCustomBackground() async {
    String? picked;
    try {
      picked = await _picker.pick();
    } on ImagePickException catch (error) {
      throw DailyException(error.message);
    } catch (_) {
      throw const DailyException('打开相册失败，请再试一次。');
    }
    if (picked == null) return false;
    String saved;
    try {
      saved = await _storage.importBackground(picked);
    } catch (_) {
      throw const DailyException('没能保存这张照片，请换一张再试。');
    }
    final oldPath = _customBackgroundPath;
    final tone = await _toneAnalyzer(saved) ?? kDefaultTone;
    _customTone = tone;
    _customBackgroundPath = saved;
    _backgroundId = kCustomBackgroundId;
    notifyListeners();
    await _persist();
    if (oldPath != null && oldPath != saved) {
      try {
        await _storage.deleteFile(oldPath);
      } catch (_) {
        // A leftover old wallpaper is harmless; the new one is already saved.
      }
    }
    return true;
  }

  Future<void> removeCustomBackground() async {
    final path = _customBackgroundPath;
    if (path == null) return;
    _customBackgroundPath = null;
    _customTone = null;
    if (_backgroundId == kCustomBackgroundId) {
      _backgroundId = kDefaultBackgroundId;
    }
    notifyListeners();
    await _persist();
    try {
      await _storage.deleteFile(path);
    } catch (_) {
      // Ignore cleanup failures; state no longer references the file.
    }
  }

  // ------------------------------------------------------------------ diary
  DiaryEntry addEntry({
    required String title,
    required String content,
    required String mood,
  }) {
    final cleanTitle = title.trim();
    final cleanContent = content.trim();
    if (cleanTitle.isEmpty && cleanContent.isEmpty) {
      throw const DailyException('写点什么再保存吧，一句话也很好。');
    }
    if (cleanTitle.runes.length > 36) {
      throw const DailyException('标题最多写 36 个字。');
    }
    if (cleanContent.runes.length > 6000) {
      throw const DailyException('这一篇有点长，先分成两篇吧（最多 6000 字）。');
    }
    final stamp = _clock();
    final entry = DiaryEntry(
      id: _newId('entry'),
      title: cleanTitle.isEmpty ? '无题手记' : cleanTitle,
      content: cleanContent,
      mood: mood.trim().isEmpty ? 'calm' : mood,
      createdAt: stamp,
      updatedAt: stamp,
    );
    _entries.insert(0, entry);
    notifyListeners();
    unawaited(_persist());
    return entry;
  }

  DiaryEntry updateEntry(
    String id, {
    required String title,
    required String content,
    required String mood,
  }) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index < 0) throw const DailyException('这篇手记已经不在了。');
    final cleanTitle = title.trim();
    final cleanContent = content.trim();
    if (cleanTitle.isEmpty && cleanContent.isEmpty) {
      throw const DailyException('写点什么再保存吧，一句话也很好。');
    }
    if (cleanTitle.runes.length > 36) {
      throw const DailyException('标题最多写 36 个字。');
    }
    if (cleanContent.runes.length > 6000) {
      throw const DailyException('这一篇有点长，先分成两篇吧（最多 6000 字）。');
    }
    final updated = _entries[index].copyWith(
      title: cleanTitle.isEmpty ? '无题手记' : cleanTitle,
      content: cleanContent,
      mood: mood.trim().isEmpty ? 'calm' : mood,
      updatedAt: _clock(),
    );
    _entries[index] = updated;
    notifyListeners();
    unawaited(_persist());
    return updated;
  }

  void deleteEntry(String id) {
    final before = _entries.length;
    _entries.removeWhere((e) => e.id == id);
    if (_entries.length == before) return;
    notifyListeners();
    unawaited(_persist());
  }

  // ----------------------------------------------------------------- dishes
  Dish addDish(
    String rawName, {
    required int colorIndex,
    DishKind kind = DishKind.meal,
  }) {
    final name = rawName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) throw const DailyException('先写下菜名吧。');
    if (name.runes.length > kMaxDishNameRunes) {
      throw const DailyException('菜名最多 $kMaxDishNameRunes 个字。');
    }
    if (_dishes.any((d) => d.name.toLowerCase() == name.toLowerCase())) {
      throw DailyException('已经有「$name」啦。');
    }
    if (enabledDishCount >= kMaxWheelDishes) {
      throw const DailyException('转盘最多放 $kMaxWheelDishes 道菜，先关掉一道吧。');
    }
    if (_dishes.length >= kMaxDishLibrary) {
      throw const DailyException('菜品库最多 $kMaxDishLibrary 道菜，先删掉一道自定义菜吧。');
    }
    final dish = Dish(
      id: _newId('dish'),
      name: name,
      colorIndex:
          ((colorIndex % kDishColorCount) + kDishColorCount) % kDishColorCount,
      isDefault: false,
      enabled: true,
      kind: kind,
    );
    _dishes.add(dish);
    notifyListeners();
    unawaited(_persist());
    return dish;
  }

  void toggleDish(String id) {
    final index = _dishes.indexWhere((d) => d.id == id);
    if (index < 0) return;
    final dish = _dishes[index];
    if (dish.enabled && enabledCountOf(dish.kind) <= kMinDishesPerKind) {
      throw DailyException('${dish.kind.label}至少留两道在转盘上。');
    }
    if (!dish.enabled && enabledDishCount >= kMaxWheelDishes) {
      throw const DailyException('转盘最多放 $kMaxWheelDishes 道菜，先关掉一道吧。');
    }
    _dishes[index] = dish.copyWith(enabled: !dish.enabled);
    notifyListeners();
    unawaited(_persist());
  }

  void deleteDish(String id) {
    final index = _dishes.indexWhere((d) => d.id == id);
    if (index < 0) return;
    final dish = _dishes[index];
    if (dish.isDefault) throw const DailyException('默认菜品可以关掉，不必删除。');
    if (dish.enabled && enabledCountOf(dish.kind) <= kMinDishesPerKind) {
      throw DailyException('${dish.kind.label}至少留两道在转盘上。');
    }
    _dishes.removeAt(index);
    notifyListeners();
    unawaited(_persist());
  }

  // ------------------------------------------------------------------ meals
  int colorForDishName(String rawName) {
    final name = rawName.trim().toLowerCase();
    for (final dish in _dishes) {
      if (dish.name.toLowerCase() == name) return dish.colorIndex;
    }
    var hash = 0;
    for (final rune in name.runes) {
      hash = (hash * 31 + rune) & 0x7fffffff;
    }
    return hash % kDishColorCount;
  }

  MealRecord recordMeal({
    required String dishName,
    required MealPeriod period,
    int? colorIndex,
    DishKind? kind,
    String source = 'manual',
  }) {
    final name = dishName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) throw const DailyException('先告诉我吃了什么吧。');
    if (name.runes.length > 20) throw const DailyException('菜名最多 20 个字。');
    final stamp = _clock();
    DishKind? resolvedKind = kind;
    if (resolvedKind == null) {
      for (final dish in _dishes) {
        if (dish.name.toLowerCase() == name.toLowerCase()) {
          resolvedKind = dish.kind;
          break;
        }
      }
    }
    final meal = MealRecord(
      id: _newId('meal'),
      dateKey: dateKey(stamp),
      dishName: name,
      colorIndex: colorIndex ?? colorForDishName(name),
      period: period,
      createdAt: stamp,
      source: source,
      kind: resolvedKind ?? DishKind.meal,
    );
    _meals.insert(0, meal);
    notifyListeners();
    unawaited(_persist());
    return meal;
  }

  void deleteMeal(String id) {
    final before = _meals.length;
    _meals.removeWhere((m) => m.id == id);
    if (_meals.length == before) return;
    notifyListeners();
    unawaited(_persist());
  }

  @override
  void dispose() {
    spinEnergy.dispose();
    super.dispose();
  }
}
