import 'package:daily/app.dart';
import 'package:daily/logic/daily_controller.dart';
import 'package:daily/models/daily_models.dart';
import 'package:daily/services/background_image_picker.dart';
import 'package:daily/services/daily_storage.dart';
import 'package:daily/widgets/sheet_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryStorage implements DailyStorage {
  String? raw;
  final Map<String, String> files = {};

  @override
  Future<String?> readState() async => raw;

  @override
  Future<void> writeState(String json) async => raw = json;

  @override
  Future<String> importBackground(String sourcePath) async {
    final target = '/test/background_${files.length + 1}.jpg';
    files[target] = sourcePath;
    return target;
  }

  @override
  Future<void> deleteFile(String path) async => files.remove(path);

  @override
  Future<bool> exists(String path) async => files.containsKey(path);
}

class _FakePicker implements BackgroundImagePicker {
  _FakePicker([this.result]);

  final String? result;

  @override
  Future<String?> pick() async => result;
}

Future<DailyController> _controller(
  WidgetTester tester, {
  String? pickedPhoto,
  ToneAnalyzer? toneAnalyzer,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final controller = DailyController(
    storage: _MemoryStorage(),
    picker: _FakePicker(pickedPhoto),
    toneAnalyzer: toneAnalyzer,
    clock: () => DateTime(2026, 12, 25, 18, 8),
  );
  await controller.load();
  return controller;
}

Future<void> _settle(WidgetTester tester, [int milliseconds = 900]) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: milliseconds));
}

Future<void> _dispose(WidgetTester tester, DailyController controller) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
  controller.dispose();
}

void main() {
  testWidgets(
    'home is minimal, renders in daylight and theme toggle switches to night',
    (tester) async {
      final controller = await _controller(tester);
      await tester.pumpWidget(DailyApp(controller: controller));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('把今天，\n尝一口。'), findsOneWidget);
      expect(find.text('今日食单'), findsOneWidget);
      expect(find.text('还没开动'), findsOneWidget);
      expect(find.text('手记'), findsWidgets);
      expect(find.text('写下第一篇'), findsOneWidget);
      expect(find.text('食记'), findsOneWidget);
      expect(find.text('DAILY TASTE'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('theme-toggle')));
      await _settle(tester, 900);
      expect(controller.isNight, isTrue);
      expect(tester.takeException(), isNull);
      await _dispose(tester, controller);
    },
  );

  testWidgets(
    'mixed wheel spins, records a result and history opens with one tap',
    (tester) async {
      final controller = await _controller(tester);
      await tester.pumpWidget(DailyApp(controller: controller));
      await _settle(tester);
      await tester.tap(find.text('转盘'));
      await _settle(tester, 650);
      expect(find.text('今天吃什么？'), findsOneWidget);
      expect(find.text('正餐'), findsOneWidget);
      expect(find.text('甜点'), findsOneWidget);
      expect(find.text('混合'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('开转'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('正在挑选…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 6000));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('记下'), findsOneWidget);
      expect(controller.todayMeals, isEmpty);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('记下'));
      await _settle(tester, 500);
      expect(controller.todayMeals.length, 1);
      expect(controller.todayMeals.single.source, 'wheel');
      expect(find.text('已记下'), findsOneWidget);
      final dishName = controller.todayMeals.single.dishName;

      await tester.tap(find.text('手记'));
      await _settle(tester, 700);
      expect(find.text('还没开动'), findsNothing);
      expect(find.text(dishName), findsOneWidget);

      await tester.tap(find.text('食记'));
      await _settle(tester, 550);
      expect(find.byType(DailySheetFrame), findsOneWidget);
      expect(find.text('食记'), findsWidgets);
      expect(find.text(dishName), findsWidgets);
      expect(tester.takeException(), isNull);
      await _dispose(tester, controller);
    },
  );

  testWidgets('dessert mode spins only desserts and records their kind', (
    tester,
  ) async {
    final controller = await _controller(tester);
    await tester.pumpWidget(DailyApp(controller: controller));
    await _settle(tester);
    await tester.tap(find.text('转盘'));
    await _settle(tester, 650);

    await tester.tap(find.text('甜点'));
    await _settle(tester, 600);
    expect(controller.wheelMode, WheelMode.dessert);
    expect(controller.wheelDishes.length, 4);
    expect(
      controller.wheelDishes.every((d) => d.kind == DishKind.dessert),
      isTrue,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('开转'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 6200));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('记下'), findsOneWidget);
    await tester.tap(find.text('记下'));
    await _settle(tester, 500);
    expect(controller.todayMeals.single.kind, DishKind.dessert);
    expect(tester.takeException(), isNull);
    await _dispose(tester, controller);
  });

  testWidgets(
    'journal can be written, edited and deleted from the real screens',
    (tester) async {
      final controller = await _controller(tester);
      await tester.pumpWidget(DailyApp(controller: controller));
      await _settle(tester);

      await tester.tap(find.text('写下第一篇'));
      await _settle(tester, 600);
      expect(find.text('新的一篇'), findsOneWidget);
      expect(find.text('悲伤'), findsOneWidget);
      expect(find.text('愤怒'), findsOneWidget);
      expect(find.text('焦虑'), findsOneWidget);
      expect(find.text('兴奋'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField).at(0), '周末的番茄面');
      await tester.enterText(
        find.byType(TextField).at(1),
        '汤很热，心也暖了。\n下次还要加一颗蛋。',
      );
      await tester.pump();
      await tester.tap(find.text('保存'));
      await _settle(tester, 750);
      expect(controller.entries.length, 1);
      expect(find.text('周末的番茄面'), findsOneWidget);
      expect(find.text('写下第一篇'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('周末的番茄面'));
      await _settle(tester, 600);
      expect(find.text('编辑手记'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).at(1),
        '汤很热，心也暖了。\n下次还要加两颗蛋。',
      );
      await tester.pump();
      await tester.tap(find.text('保存'));
      await _settle(tester, 750);
      expect(controller.entries.single.content, contains('两颗蛋'));
      expect(find.textContaining('两颗蛋'), findsOneWidget);

      await tester.tap(find.text('周末的番茄面'));
      await _settle(tester, 600);
      await tester.tap(find.text('删除这篇手记'));
      await _settle(tester, 350);
      expect(find.text('删除这篇手记？'), findsOneWidget);
      await tester.tap(find.text('删除'));
      await _settle(tester, 750);
      expect(controller.entries, isEmpty);
      expect(find.text('写下第一篇'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _dispose(tester, controller);
    },
  );

  testWidgets('dishes can be customised and a manual meal can be logged', (
    tester,
  ) async {
    final controller = await _controller(tester);
    await tester.pumpWidget(DailyApp(controller: controller));
    await _settle(tester);
    await tester.tap(find.text('转盘'));
    await _settle(tester, 650);

    await tester.tap(find.text('菜品'));
    await _settle(tester, 550);
    expect(find.byType(DailySheetFrame), findsOneWidget);
    expect(find.text('菜品'), findsWidgets);
    expect(find.text('已上转盘 10 / 128'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).last, '测试炒饭');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await _settle(tester, 450);
    expect(controller.dishes.any((d) => d.name == '测试炒饭'), isTrue);
    expect(find.text('已上转盘 11 / 128'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -360));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('测试炒饭'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await _settle(tester, 550);
    expect(find.byType(DailySheetFrame), findsNothing);

    await tester.tap(find.text('手记'));
    await _settle(tester, 700);
    await tester.tap(find.text('记一餐'));
    await _settle(tester, 550);
    expect(find.byType(DailySheetFrame), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '测试炒饭');
    await tester.pump();
    await tester.tap(find.text('记下'));
    await _settle(tester, 650);
    expect(controller.todayMeals.single.dishName, '测试炒饭');
    expect(controller.todayMeals.single.kind, DishKind.meal);
    expect(find.text('还没开动'), findsNothing);
    expect(find.text('测试炒饭'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester, controller);
  });

  testWidgets(
    'appearance page switches theme and built-in wallpaper drives the palette',
    (tester) async {
      final controller = await _controller(
        tester,
        pickedPhoto: '/test/photo.jpg',
        toneAnalyzer: (_) async => kChromeDayTone,
      );
      await tester.pumpWidget(DailyApp(controller: controller));
      await _settle(tester);
      expect(
        find.byKey(const ValueKey('preset-ambient-atmosphere')),
        findsOneWidget,
      );
      await tester.tap(find.text('装扮'));
      await _settle(tester, 700);
      expect(find.text('我的日尝'), findsOneWidget);
      expect(find.text('日间'), findsOneWidget);
      expect(find.text('夜间'), findsOneWidget);
      expect(find.text('底图'), findsOneWidget);
      expect(find.text('自定义底图'), findsOneWidget);
      expect(find.text('仅保存在本机'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('theme-night-option')));
      await _settle(tester, 900);
      expect(controller.isNight, isTrue);
      expect(controller.activeTone, kChromeNightTone);
      await tester.tap(find.byKey(const ValueKey('wallpaper-editorial')));
      await _settle(tester, 950);
      expect(controller.backgroundId, 'editorial');
      expect(controller.activeTone, kEditorialNightTone);
      expect(
        find.byKey(const ValueKey('preset-ambient-atmosphere')),
        findsOneWidget,
      );
      expect(await controller.chooseCustomBackground(), isTrue);
      await _settle(tester, 1000);
      expect(controller.backgroundId, kCustomBackgroundId);
      // A personal photo is shown on its own: no preset orbs, ribbons or bubbles.
      expect(
        find.byKey(const ValueKey('preset-ambient-atmosphere')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await _dispose(tester, controller);
    },
  );

  testWidgets('a dense 128-dish wheel renders cleanly, spins and records', (
    tester,
  ) async {
    final controller = await _controller(tester);
    for (var i = 0; i < 118; i++) {
      controller.addDish(
        '菜${i + 1}',
        colorIndex: i % kDishColorCount,
        kind: i % 4 == 0 ? DishKind.dessert : DishKind.meal,
      );
    }
    expect(controller.enabledDishCount, 128);
    expect(controller.wheelDishes.length, 128);
    await tester.pumpWidget(DailyApp(controller: controller));
    await _settle(tester);
    await tester.tap(find.text('转盘'));
    await _settle(tester, 700);
    expect(find.text('今天吃什么？'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('开转'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 6200));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('记下'), findsOneWidget);
    await tester.tap(find.text('记下'));
    await _settle(tester, 500);
    expect(controller.todayMeals.length, 1);
    expect(
      controller.dishes.any(
        (d) => d.name == controller.todayMeals.single.dishName,
      ),
      isTrue,
    );
    expect(find.text('已记下'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester, controller);
  });

  testWidgets('launch title sequence plays once on cold start, not on resume', (
    tester,
  ) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    final controller = await _controller(tester);
    await tester.pumpWidget(
      DailyApp(controller: controller, showLaunchSplash: true),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('launch-splash')), findsOneWidget);
    expect(find.text('日尝'), findsWidgets);
    // Still in the short title sequence around its midpoint.
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.byKey(const ValueKey('launch-splash')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.byKey(const ValueKey('launch-splash')), findsNothing);
    expect(find.text('写下第一篇'), findsOneWidget);

    // Leaving to the background and returning must not replay the curtain.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(milliseconds: 280));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byKey(const ValueKey('launch-splash')), findsNothing);
    expect(find.text('写下第一篇'), findsOneWidget);

    // Neither does moving around inside the app.
    await tester.tap(find.text('转盘'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('launch-splash')), findsNothing);
    expect(tester.takeException(), isNull);
    await _dispose(tester, controller);
  });
}
