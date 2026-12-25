import 'package:daily/logic/date_helpers.dart';
import 'package:daily/models/daily_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DiaryEntry JSON round-trip keeps every field', () {
    final entry = DiaryEntry(
      id: 'e1',
      title: '冬夜的番茄面',
      content: '热气把窗户染成一片雾。',
      mood: 'happy',
      createdAt: DateTime(2026, 12, 25, 19, 30),
      updatedAt: DateTime(2026, 12, 25, 20, 1),
    );
    final restored = DiaryEntry.tryParse(entry.toJson())!;
    expect(restored.id, entry.id);
    expect(restored.title, entry.title);
    expect(restored.content, entry.content);
    expect(restored.mood, entry.mood);
    expect(restored.createdAt, entry.createdAt);
    expect(restored.updatedAt, entry.updatedAt);
  });

  test('malformed records are skipped instead of throwing', () {
    expect(DiaryEntry.tryParse(null), isNull);
    expect(
      DiaryEntry.tryParse({'id': 'x', 'title': '缺少日期', 'content': ''}),
      isNull,
    );
    expect(Dish.tryParse({'id': 'd', 'name': '   '}), isNull);
    expect(MealRecord.tryParse({'id': 'm', 'dishName': '面'}), isNull);
  });

  test(
    'Dish glyph uses the first Unicode code point and colours wrap safely',
    () {
      const dish = Dish(
        id: 'd',
        name: '🍜 汤面',
        colorIndex: 14,
        isDefault: false,
        enabled: true,
      );
      expect(dish.glyph, '🍜');
      final restored = Dish.tryParse({...dish.toJson(), 'colorIndex': -1})!;
      expect(restored.colorIndex, kDishColorCount - 1);
      expect(kDefaultDishes.length, 10);
      expect(
        kDefaultDishes.every(
          (d) =>
              d.enabled && d.colorIndex >= 0 && d.colorIndex < kDishColorCount,
        ),
        isTrue,
      );
      expect(
        kDefaultDishes.map((d) => d.id).toSet().length,
        kDefaultDishes.length,
      );
    },
  );

  test('MealRecord round-trip and MealPeriod fallback', () {
    final meal = MealRecord(
      id: 'm1',
      dateKey: '2026-12-25',
      dishName: '寿司拼盘',
      colorIndex: 4,
      period: MealPeriod.lateNight,
      createdAt: DateTime(2026, 12, 25, 23, 10),
      source: 'wheel',
    );
    final restored = MealRecord.tryParse(meal.toJson())!;
    expect(restored.period, MealPeriod.lateNight);
    expect(restored.dishName, '寿司拼盘');
    expect(restored.glyph, '寿');
    expect(restored.source, 'wheel');
    expect(MealPeriod.fromId('unknown'), MealPeriod.lunch);
    expect(MealPeriod.fromId(null), MealPeriod.lunch);
  });

  test('date helpers format a fixed winter Friday and pick meal periods', () {
    final date = DateTime(2026, 12, 25, 18, 8);
    expect(dateKey(date), '2026-12-25');
    expect(clockLabel(date), '18:08');
    expect(weekdayCN(date), '星期五');
    expect(englishWeekday(date), 'FRIDAY');
    expect(englishMonth(date), 'DEC');
    expect(monthDay(date), '12月25日');
    expect(periodForHour(8), MealPeriod.breakfast);
    expect(periodForHour(12), MealPeriod.lunch);
    expect(periodForHour(15), MealPeriod.tea);
    expect(periodForHour(18), MealPeriod.dinner);
    expect(periodForHour(1), MealPeriod.lateNight);
    expect(greetingForHour(8), contains('早安'));
    expect(greetingForHour(18), contains('晚上好'));
    expect(greetingForHour(1), contains('夜深'));
    expect(entryDayLabel(DateTime(2026, 12, 25, 8), date), '今天');
    expect(entryDayLabel(DateTime(2026, 12, 24, 23), date), '昨天');
    expect(entryDayLabel(DateTime(2026, 11, 2), date), '11月2日');
    expect(entryDayLabel(DateTime(2025, 12, 25), date), '2025年12月25日');
  });

  test('six vanguard wallpapers each have a distinct day and night asset', () {
    expect(kBackgroundPresets.length, 6);
    expect(
      kBackgroundPresets.map((p) => p.id),
      containsAll([
        'editorial',
        'chrome',
        'construct',
        'acid',
        'drape',
        'monolith',
      ]),
    );
    expect(kDefaultBackgroundId, 'chrome');
    final assets = <String>{};
    for (final preset in kBackgroundPresets) {
      expect(preset.assetFor(night: false), preset.dayAsset);
      expect(preset.assetFor(night: true), preset.nightAsset);
      expect(preset.dayTone == preset.nightTone, isFalse);
      expect(assets.add(preset.dayAsset), isTrue);
      expect(assets.add(preset.nightAsset), isTrue);
    }
    expect(assets.length, 12);
  });

  test('dish capacity is 128 and category defaults stay intact', () {
    expect(kMaxWheelDishes, 128);
    expect(kMaxDishLibrary, 128);
    expect(kMinDishesPerKind, 2);
    expect(DishKind.fromId('dessert'), DishKind.dessert);
    expect(DishKind.fromId('unknown'), DishKind.meal);
    expect(WheelMode.fromId('invalid'), WheelMode.mixed);
  });
}
