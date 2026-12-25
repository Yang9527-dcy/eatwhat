import 'dart:convert';
import 'dart:io';

import 'package:daily/logic/daily_controller.dart';
import 'package:daily/models/daily_models.dart';
import 'package:daily/services/background_image_picker.dart';
import 'package:daily/services/daily_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryStorage implements DailyStorage {
  String? raw;
  final Map<String, String> files = {};
  final Set<String> deleted = {};
  int imports = 0;

  @override
  Future<String?> readState() async => raw;

  @override
  Future<void> writeState(String json) async => raw = json;

  @override
  Future<String> importBackground(String sourcePath) async {
    imports++;
    final target = '/local/custom_$imports.jpg';
    files[target] = sourcePath;
    return target;
  }

  @override
  Future<void> deleteFile(String path) async {
    deleted.add(path);
    files.remove(path);
  }

  @override
  Future<bool> exists(String path) async =>
      files.containsKey(path) || path.startsWith('/local/');
}

class FakePicker implements BackgroundImagePicker {
  String? next = '/cache/pick.jpg';
  bool fail = false;
  bool cancelled = false;
  int calls = 0;

  @override
  Future<String?> pick() async {
    calls++;
    if (fail) throw const ImagePickException('相册暂时打不开');
    if (cancelled) return null;
    return next;
  }
}

const WallpaperTone testBlueTone = WallpaperTone(
  baseColor: 0xFF3B82C4,
  accentColor: 0xFFF26B38,
  secondaryColor: 0xFF3B9B75,
);

void main() {
  late MemoryStorage storage;
  late FakePicker picker;
  late DateTime current;
  late DailyController controller;

  Future<DailyController> make({String? raw}) async {
    storage = MemoryStorage()..raw = raw;
    picker = FakePicker();
    current = DateTime(2026, 12, 25, 18, 8);
    final c = DailyController(
      storage: storage,
      picker: picker,
      clock: () => current,
      toneAnalyzer: (path) async => testBlueTone,
    );
    await c.load();
    return c;
  }

  setUp(() async {
    controller = await make();
  });

  tearDown(() {
    controller.dispose();
  });

  test('first launch starts in the chrome day studio with ten dishes', () {
    expect(controller.isLoaded, isTrue);
    expect(controller.isNight, isFalse);
    expect(controller.backgroundId, kDefaultBackgroundId);
    expect(controller.activeTone, kChromeDayTone);
    expect(controller.activePreset.name, '液铬');
    expect(controller.entries, isEmpty);
    expect(controller.meals, isEmpty);
    expect(controller.todayMeals, isEmpty);
    expect(controller.dishes.length, 10);
    expect(controller.enabledDishCount, 10);
    expect(controller.wheelMode, WheelMode.mixed);
    expect(controller.wheelDishes.length, 10);
    expect(controller.enabledCountOf(DishKind.meal), 6);
    expect(controller.enabledCountOf(DishKind.dessert), 4);
    expect(controller.todayKey, '2026-12-25');
  });

  test('diary entries can be written, edited and deleted', () async {
    expect(
      () => controller.addEntry(title: '  ', content: ' ', mood: 'calm'),
      throwsA(isA<DailyException>()),
    );
    final first = controller.addEntry(
      title: '  冬日的第一碗面  ',
      content: '  汤很热。\n心也暖了。  ',
      mood: 'happy',
    );
    expect(first.title, '冬日的第一碗面');
    expect(first.content, '汤很热。\n心也暖了。');
    expect(first.createdAt, current);
    expect(controller.entries.single.id, first.id);
    await pumpEventQueue();
    expect(storage.raw, contains('冬日的第一碗面'));

    current = current.add(const Duration(minutes: 23));
    final updated = controller.updateEntry(
      first.id,
      title: '',
      content: '只留下正文。',
      mood: 'calm',
    );
    expect(updated.title, '无题手记');
    expect(updated.content, '只留下正文。');
    expect(updated.createdAt, DateTime(2026, 12, 25, 18, 8));
    expect(updated.updatedAt, current);
    expect(updated.mood, 'calm');

    final second = controller.addEntry(title: '第二篇', content: '', mood: 'cozy');
    expect(controller.entries.first.id, second.id);
    expect(controller.entries.length, 2);
    controller.deleteEntry(first.id);
    expect(controller.entries.single.id, second.id);
    expect(
      () => controller.updateEntry(
        'missing',
        title: 'x',
        content: 'y',
        mood: 'calm',
      ),
      throwsA(isA<DailyException>()),
    );
  });

  test('diary state survives a reload from storage', () async {
    controller.addEntry(title: '留在这里', content: '重启也还在。', mood: 'calm');
    controller.setNight(true);
    controller.selectBackground('chrome');
    await pumpEventQueue();
    final saved = storage.raw;
    controller.dispose();
    controller = await make(raw: saved);
    expect(controller.isNight, isTrue);
    expect(controller.backgroundId, 'chrome');
    expect(controller.activeTone, kChromeNightTone);
    expect(controller.entries.single.title, '留在这里');
  });

  test('custom dishes validate names, accept a 128-dish wheel and enforce both caps', () async {
    expect(
      () => controller.addDish(' ', colorIndex: 0),
      throwsA(isA<DailyException>()),
    );
    expect(
      () => controller.addDish('一二三四五六七八九', colorIndex: 0),
      throwsA(isA<DailyException>()),
    );
    expect(
      () => controller.addDish('番茄牛腩面', colorIndex: 0),
      throwsA(isA<DailyException>()),
    );

    final a = controller.addDish('  螺蛳粉  ', colorIndex: 10);
    final b = controller.addDish('牛肉拉面', colorIndex: 11);
    expect(a.name, '螺蛳粉');
    expect(a.glyph, '螺');
    expect(a.isDefault, isFalse);
    expect(a.kind, DishKind.meal);
    expect(controller.enabledDishCount, 12);
    final fillers = <Dish>[];
    for (var i = 12; i < kMaxWheelDishes; i++) {
      fillers.add(controller.addDish('菜$i', colorIndex: i));
    }
    expect(controller.enabledDishCount, kMaxWheelDishes);
    expect(controller.wheelDishes.length, kMaxWheelDishes);
    expect(
      () => controller.addDish('第三道', colorIndex: 0),
      throwsA(isA<DailyException>()),
    );

    controller.toggleDish(b.id);
    expect(controller.enabledDishCount, 127);
    expect(controller.wheelDishes.any((d) => d.id == b.id), isFalse);
    // The library is full at 128 even though one dish is switched off.
    expect(
      () => controller.addDish('额外菜', colorIndex: 0),
      throwsA(
        isA<DailyException>().having(
          (e) => e.message,
          'message',
          contains('菜品库最多'),
        ),
      ),
    );
    controller.deleteDish(fillers.last.id);
    final c = controller.addDish('酸辣粉', colorIndex: -1);
    expect(c.colorIndex, kDishColorCount - 1);
    expect(controller.enabledDishCount, 127);
    controller.toggleDish(b.id);
    expect(controller.enabledDishCount, kMaxWheelDishes);
    expect(controller.wheelDishes.any((d) => d.id == b.id), isTrue);

    expect(
      () => controller.deleteDish('default-noodles'),
      throwsA(isA<DailyException>()),
    );
    controller.deleteDish(c.id);
    expect(controller.dishes.any((d) => d.id == c.id), isFalse);
    expect(controller.enabledDishCount, 127);
  });

  test('each kind keeps at least two dishes on the wheel', () {
    final meals = controller.dishes
        .where((d) => d.kind == DishKind.meal)
        .toList();
    final desserts = controller.dishes
        .where((d) => d.kind == DishKind.dessert)
        .toList();
    expect(meals.length, 6);
    expect(desserts.length, 4);
    for (final dish in meals.skip(2)) {
      controller.toggleDish(dish.id);
    }
    for (final dish in desserts.skip(2)) {
      controller.toggleDish(dish.id);
    }
    expect(controller.enabledDishCount, 4);
    expect(controller.enabledCountOf(DishKind.meal), 2);
    expect(controller.enabledCountOf(DishKind.dessert), 2);
    expect(
      () => controller.toggleDish(meals[0].id),
      throwsA(isA<DailyException>()),
    );
    expect(
      () => controller.toggleDish(desserts[0].id),
      throwsA(isA<DailyException>()),
    );
    expect(controller.wheelDishes.length, 4);
    controller.toggleDish(meals[2].id);
    expect(controller.enabledCountOf(DishKind.meal), 3);
  });

  test(
    'wheel modes filter meals, desserts or mix both, and the choice persists',
    () async {
      expect(controller.wheelMode, WheelMode.mixed);
      expect(controller.wheelDishes.length, 10);
      controller.setWheelMode(WheelMode.meal);
      expect(
        controller.wheelDishes.every((d) => d.kind == DishKind.meal),
        isTrue,
      );
      expect(controller.wheelDishes.map((d) => d.name), [
        '番茄牛腩面',
        '照烧鸡腿饭',
        '鲜肉小馄饨',
        '牛油果沙拉',
        '寿司拼盘',
        '麻辣香锅',
      ]);
      controller.setWheelMode(WheelMode.dessert);
      expect(
        controller.wheelDishes.every((d) => d.kind == DishKind.dessert),
        isTrue,
      );
      expect(controller.wheelDishes.map((d) => d.name), [
        '抹茶巴斯克',
        '珍珠奶茶',
        '草莓蛋糕',
        '芒果班戟',
      ]);
      await pumpEventQueue();
      final saved = storage.raw;
      controller.dispose();
      controller = await make(raw: saved);
      expect(controller.wheelMode, WheelMode.dessert);
      controller.setWheelMode(WheelMode.mixed);
      expect(controller.wheelDishes.length, 10);
    },
  );

  test('custom desserts join the dessert wheel, mixed wheel and records', () {
    final pudding = controller.addDish(
      '焦糖布丁',
      colorIndex: 7,
      kind: DishKind.dessert,
    );
    expect(pudding.kind, DishKind.dessert);
    controller.setWheelMode(WheelMode.dessert);
    expect(controller.wheelDishes.any((d) => d.id == pudding.id), isTrue);
    controller.setWheelMode(WheelMode.meal);
    expect(controller.wheelDishes.any((d) => d.id == pudding.id), isFalse);
    controller.setWheelMode(WheelMode.mixed);
    expect(controller.wheelDishes.any((d) => d.id == pudding.id), isTrue);
    final record = controller.recordMeal(
      dishName: '焦糖布丁',
      period: MealPeriod.tea,
      kind: DishKind.dessert,
      source: 'manual',
    );
    expect(record.kind, DishKind.dessert);
    final inferred = controller.recordMeal(
      dishName: '珍珠奶茶',
      period: MealPeriod.tea,
    );
    expect(inferred.kind, DishKind.dessert);
  });

  test(
    'wheel result and manual meals are recorded for the right day and period',
    () async {
      final wheelMeal = controller.recordMeal(
        dishName: '寿司拼盘',
        period: MealPeriod.dinner,
        colorIndex: 4,
        source: 'wheel',
      );
      expect(wheelMeal.dateKey, '2026-12-25');
      expect(wheelMeal.colorIndex, 4);
      expect(wheelMeal.source, 'wheel');
      expect(wheelMeal.kind, DishKind.meal);
      expect(controller.todayMeals.single.id, wheelMeal.id);

      final manual = controller.recordMeal(
        dishName: '  楼下的煎饼果子  ',
        period: MealPeriod.breakfast,
      );
      expect(manual.dishName, '楼下的煎饼果子');
      expect(manual.source, 'manual');
      expect(manual.kind, DishKind.meal);
      expect(manual.colorIndex, controller.colorForDishName('楼下的煎饼果子'));
      expect(controller.todayMeals.map((m) => m.id), [manual.id, wheelMeal.id]);
      expect(
        () => controller.recordMeal(dishName: ' ', period: MealPeriod.lunch),
        throwsA(isA<DailyException>()),
      );
      await pumpEventQueue();
      expect(storage.raw, contains('寿司拼盘'));

      current = DateTime(2026, 12, 26, 8, 15);
      expect(controller.todayMeals, isEmpty);
      final nextDay = controller.recordMeal(
        dishName: '番茄牛腩面',
        period: MealPeriod.breakfast,
        colorIndex: 0,
      );
      expect(nextDay.dateKey, '2026-12-26');
      expect(controller.meals.length, 3);
      controller.deleteMeal(nextDay.id);
      expect(controller.todayMeals, isEmpty);
      expect(controller.meals.length, 2);
    },
  );

  test('dish colour is deterministic for an unknown manual dish', () {
    final a = controller.colorForDishName('烤红薯');
    final b = controller.colorForDishName(' 烤红薯 ');
    expect(a, b);
    expect(a, inInclusiveRange(0, kDishColorCount - 1));
    expect(controller.colorForDishName('寿司拼盘'), 5);
  });

  test('theme and built-in wallpaper choices drive tone and persist', () async {
    controller.setNight(true);
    controller.setNight(true);
    expect(controller.activeTone, kChromeNightTone);
    controller.selectBackground('acid');
    expect(controller.activePreset.name, '酸环');
    expect(
      controller.activePreset.assetFor(night: true),
      contains('acid_night'),
    );
    expect(controller.activeTone, kAcidNightTone);
    controller.setNight(false);
    expect(controller.activeTone, kAcidDayTone);
    await pumpEventQueue();
    final saved = jsonDecode(storage.raw!) as Map<String, dynamic>;
    expect(saved['theme'], 'day');
    expect(saved['backgroundId'], 'acid');
    expect(saved['schemaVersion'], DailyController.schemaVersion);
    controller.toggleTheme();
    expect(controller.isNight, isTrue);
  });

  test('custom wallpaper is imported with its extracted tone, applied, replaced and removed', () async {
    final applied = await controller.chooseCustomBackground();
    expect(applied, isTrue);
    expect(controller.backgroundId, kCustomBackgroundId);
    expect(controller.customBackgroundPath, '/local/custom_1.jpg');
    expect(controller.customTone, testBlueTone);
    expect(controller.activeTone, testBlueTone);
    expect(controller.activePreset.id, kDefaultBackgroundId);
    await pumpEventQueue();
    expect(storage.raw, contains('/local/custom_1.jpg'));
    expect(storage.raw, contains('"customTone"'));
    final saved = storage.raw;
    controller.dispose();
    controller = await make(raw: saved);
    expect(controller.backgroundId, kCustomBackgroundId);
    expect(controller.customTone, testBlueTone);

    controller.selectBackground('monolith');
    expect(controller.backgroundId, 'monolith');
    expect(controller.activeTone, kMonolithDayTone);
    expect(controller.customBackgroundPath, '/local/custom_1.jpg');
    controller.selectBackground(kCustomBackgroundId);
    expect(controller.backgroundId, kCustomBackgroundId);
    expect(controller.activeTone, testBlueTone);

    storage.imports = 1;
    picker.next = '/cache/second.png';
    expect(await controller.chooseCustomBackground(), isTrue);
    expect(controller.customBackgroundPath, '/local/custom_2.jpg');
    expect(storage.deleted, contains('/local/custom_1.jpg'));

    await controller.removeCustomBackground();
    expect(controller.customBackgroundPath, isNull);
    expect(controller.customTone, isNull);
    expect(controller.backgroundId, kDefaultBackgroundId);
    expect(storage.deleted, contains('/local/custom_2.jpg'));
    expect(
      () => controller.selectBackground(kCustomBackgroundId),
      returnsNormally,
    );
    expect(controller.backgroundId, kDefaultBackgroundId);
  });

  test('cancelled or failing picker keeps the current wallpaper', () async {
    picker.cancelled = true;
    expect(await controller.chooseCustomBackground(), isFalse);
    expect(controller.backgroundId, kDefaultBackgroundId);
    picker.cancelled = false;
    picker.fail = true;
    await expectLater(
      controller.chooseCustomBackground(),
      throwsA(
        isA<DailyException>().having(
          (e) => e.message,
          'message',
          contains('相册'),
        ),
      ),
    );
    expect(controller.customBackgroundPath, isNull);
    expect(controller.backgroundId, kDefaultBackgroundId);
  });

  test('corrupted storage falls back safely; missing custom files fall back to a preset', () async {
    controller.dispose();
    controller = await make(raw: '{not json');
    expect(controller.dishes.length, 10);
    expect(controller.backgroundId, kDefaultBackgroundId);

    controller.dispose();
    controller = await make(
      raw: jsonEncode({
        'theme': 'night',
        'backgroundId': 'custom',
        'customBackgroundPath': '/local/custom_1.jpg',
        'entries': [],
        'dishes': [],
        'meals': [],
      }),
    );
    expect(controller.isNight, isTrue);
    expect(controller.backgroundId, kCustomBackgroundId);
    expect(controller.customTone, testBlueTone);
    expect(controller.dishes.length, 10);

    controller.dispose();
    controller = await make(
      raw: jsonEncode({
        'backgroundId': 'custom',
        'customBackgroundPath': '/gone/photo.jpg',
      }),
    );
    expect(controller.customBackgroundPath, isNull);
    expect(controller.backgroundId, kDefaultBackgroundId);
  });

  test(
    'restoring a damaged library re-enables dishes until every mode is ready',
    () async {
      controller.dispose();
      final damaged = kDefaultDishes
          .map((d) => d.copyWith(enabled: false).toJson())
          .toList();
      controller = await make(
        raw: jsonEncode({'schemaVersion': 2, 'dishes': damaged}),
      );
      expect(controller.enabledDishCount, 4);
      expect(controller.enabledCountOf(DishKind.meal), 2);
      expect(controller.enabledCountOf(DishKind.dessert), 2);
      expect(controller.wheelDishes.first.id, kDefaultDishes.first.id);
      expect(controller.wheelDishes[1].id, kDefaultDishes[1].id);
    },
  );

  test('version 1 data migrates: retired starters are dropped, new desserts merged, custom kept', () async {
    controller.dispose();
    final v1Dishes = [
      ...kDefaultDishes
          .where((d) => d.kind == DishKind.meal)
          .map((d) => d.toJson()),
      const Dish(
        id: 'default-tomyum',
        name: '冬阴功汤',
        colorIndex: 1,
        isDefault: true,
        enabled: true,
      ).toJson(),
      const Dish(
        id: 'custom-fries',
        name: '炸薯条',
        colorIndex: 7,
        isDefault: false,
        enabled: true,
        kind: DishKind.dessert,
      ).toJson(),
    ];
    controller = await make(
      raw: jsonEncode({'schemaVersion': 1, 'dishes': v1Dishes}),
    );
    expect(controller.dishes.any((d) => d.id == 'default-tomyum'), isFalse);
    expect(controller.dishes.any((d) => d.id == 'custom-fries'), isTrue);
    expect(controller.enabledCountOf(DishKind.dessert), 5);
    expect(controller.enabledCountOf(DishKind.meal), 6);
    expect(controller.enabledDishCount, 11);
    expect(controller.wheelDishes.length, 11);
  });

  test(
    'custom background import failure is reported without corrupting state',
    () async {
      controller.dispose();
      final failing = _ImportFailStorage();
      controller = DailyController(
        storage: failing,
        picker: picker,
        clock: () => current,
      );
      await controller.load();
      await expectLater(
        controller.chooseCustomBackground(),
        throwsA(
          isA<DailyException>().having(
            (e) => e.message,
            'message',
            contains('保存'),
          ),
        ),
      );
      expect(controller.backgroundId, kDefaultBackgroundId);
      expect(controller.customBackgroundPath, isNull);
    },
  );
}

class _ImportFailStorage extends MemoryStorage {
  @override
  Future<String> importBackground(String sourcePath) async =>
      throw const FileSystemException('disk full');
}
