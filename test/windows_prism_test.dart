import 'dart:io';

import 'package:PiliPlus/common/widgets/windows_prism.dart';
import 'package:PiliPlus/main.dart' show WindowsControls;
import 'package:PiliPlus/pages/setting/widgets/dual_slider_dialog.dart';
import 'package:PiliPlus/pages/setting/widgets/slider_dialog.dart';
import 'package:PiliPlus/pages/setting/widgets/switch_item.dart';
import 'package:PiliPlus/router/app_pages.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as p;

void main() {
  late Directory dir;
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('win_prism_');
    Hive.init(dir.path);
    GStorage.setting = await Hive.openBox('setting', bytes: Uint8List(0));
  });
  tearDownAll(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Widget app(
    Widget child, {
    bool enabled = true,
    Brightness brightness = Brightness.light,
  }) => MaterialApp(
    theme: ThemeData(
      platform: TargetPlatform.windows,
      brightness: brightness,
      switchTheme: const SwitchThemeData(
        padding: EdgeInsets.zero,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    builder: (_, navigator) =>
        WindowsPrism(enabled: enabled, child: navigator!),
    home: Scaffold(body: Center(child: child)),
  );

  test('the original Windows destinations remain registered', () {
    final routes = Routes.getPages.map((page) => page.name);
    expect(
      routes,
      containsAll([
        '/',
        '/home',
        '/hot',
        '/videoV',
        '/search',
        '/setting',
        '/fav',
        '/later',
        '/webview',
      ]),
    );
  });

  testWidgets(
    'live appearance change preserves the open route and stored setting',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => WindowsControls(child: child!),
          home: const Scaffold(body: Text('首页')),
          routes: {
            '/style': (_) => const Scaffold(
              body: SetSwitchItem(
                title: 'PrismUI 控件',
                setKey: SettingBoxKey.windowsPrism,
                defaultVal: true,
              ),
            ),
          },
        ),
      );
      final nav = tester.state<NavigatorState>(find.byType(Navigator))
        ..pushNamed('/style');
      await tester.pumpAndSettle();
      expect(find.byType(p.Switch), findsOneWidget);
      await tester.tap(find.byType(p.Switch));
      await tester.pumpAndSettle();
      expect(find.byType(Switch), findsOneWidget);
      expect(GStorage.setting.get(SettingBoxKey.windowsPrism), isFalse);
      expect(nav.canPop(), isTrue);
      await tester.tap(find.text('PrismUI 控件'));
      await tester.pumpAndSettle();
      expect(find.byType(p.Switch), findsOneWidget);
      expect(GStorage.setting.get(SettingBoxKey.windowsPrism), isTrue);
      nav.pop();
      await tester.pumpAndSettle();
      expect(find.text('首页'), findsOneWidget);
    },
  );

  testWidgets(
    'card supports distinct click, secondary click, long press and keyboard',
    (tester) async {
      final events = <String>[];
      await tester.pumpWidget(
        app(
          WinPress(
            onTap: () => events.add('open'),
            onSecondaryTap: () => events.add('menu'),
            onLongPress: () => events.add('save'),
            child: const SizedBox(width: 220, height: 120, child: Text('视频')),
          ),
        ),
      );
      final card = find.byType(WinPress);
      await tester.tap(card, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await tester.tap(
        card,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.longPress(card);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(events, ['open', 'menu', 'save', 'open']);
    },
  );

  testWidgets('appearance preserves control dimensions and native fallback', (
    tester,
  ) async {
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WinSwitch(value: true, onChanged: (_) {}),
        WinCheckbox(value: false, onChanged: (_) {}),
        WinSlider(value: .4, divisions: 10, onChanged: (_) {}),
        const WinProgress(value: .4),
      ],
    );
    await tester.pumpWidget(app(controls, enabled: false));
    expect(find.byType(p.Switch), findsNothing);
    final sizes = [
      for (final t in [WinSwitch, WinCheckbox, WinSlider, WinProgress])
        tester.getSize(find.byType(t)),
    ];
    await tester.pumpWidget(app(controls));
    expect(find.byType(p.Switch), findsOneWidget);
    expect(find.byType(p.Checkbox), findsOneWidget);
    expect(find.byType(p.LinearProgressIndicator), findsOneWidget);
    expect([
      for (final t in [WinSwitch, WinCheckbox, WinSlider, WinProgress])
        tester.getSize(find.byType(t)),
    ], sizes);
  });

  testWidgets('no Windows scope keeps original components', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              WinSwitch(value: true, onChanged: null),
              WinCheckbox(value: true, onChanged: null),
              WinSlider(value: 0.5, onChanged: null),
              WinProgress(value: 0.5),
            ],
          ),
        ),
      ),
    );
    for (final t in [Switch, Checkbox, Slider, LinearProgressIndicator]) {
      expect(find.byType(t), findsOneWidget);
    }
  });

  testWidgets('dark player override in a light app and disabled switch', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Theme(
          data: ThemeData.dark(),
          child: const WinSwitch(value: false, onChanged: null),
        ),
      ),
    );
    final element = tester.element(find.byType(p.Switch));
    expect(p.ColorScheme.of(element).brightness, Brightness.dark);
    expect(
      p.ColorScheme.of(element).primary,
      Theme.of(element).colorScheme.primary,
    );
    expect(tester.widget<p.Switch>(find.byType(p.Switch)).onChanged, isNull);
  });

  testWidgets('slider tap and arrows retain discrete values and completion', (
    tester,
  ) async {
    double value = 0;
    final commits = <double>[];
    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, update) => WinSlider(
            value: value,
            max: 10,
            divisions: 10,
            label: value.toString(),
            onChanged: (x) => update(() => value = x),
            onChangeEnd: commits.add,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(p.Slider));
    await tester.pumpAndSettle();
    expect(value, 5);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(commits, [5, 6, 7, 6, 5]);
  });

  testWidgets(
    'original single and dual slider dialogs measure, confirm and cancel',
    (tester) async {
      await tester.pumpWidget(app(const Text('设置')));
      final context = tester.element(find.text('设置'));
      final single = showDialog<double>(
        context: context,
        builder: (_) => const SliderDialog(
          title: Text('缩放'),
          value: 0,
          min: 0,
          max: 10,
          divisions: 10,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(p.Slider));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(await single, 5);
      final dual = showDialog<(double, double)>(
        context: context,
        builder: (_) => const DualSliderDialog(
          title: Text('双滑块'),
          description1: Text('最小'),
          description2: Text('最大'),
          value1: 2,
          value2: 9,
          min: 0,
          max: 10,
          divisions: 10,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(p.Slider), findsNWidgets(2));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(await dual, isNull);
    },
  );
}
