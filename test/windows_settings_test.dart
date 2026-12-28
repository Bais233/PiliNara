import 'dart:io';

import 'package:PiliPlus/common/widgets/back_detector.dart';
import 'package:PiliPlus/common/widgets/windows_glass.dart';
import 'package:PiliPlus/main.dart'
    show MyApp, WindowsControls, onAppBack, onAppKeyEvent;
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/login/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/main/view.dart' show windowsDockAccount;
import 'package:PiliPlus/pages/main/windows_dock.dart';
import 'package:PiliPlus/pages/setting/widgets/switch_item.dart';
import 'package:PiliPlus/pages/setting/windows_routes.dart';
import 'package:PiliPlus/pages/setting/windows_sections.dart';
import 'package:PiliPlus/pages/setting/windows_settings.dart';
import 'package:PiliPlus/pages/setting/windows_sidebar.dart';
import 'package:PiliPlus/router/app_pages.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kBackMouseButton;
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as p;

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pilinara_panes_');
    appSupportDirPath = tmpDirPath = downloadPath = directory.path;
    Hive.init(directory.path);
    GStorage.setting = await Hive.openBox('settings', bytes: Uint8List(0));
    GStorage.localCache = await Hive.openBox('local', bytes: Uint8List(0));
    GStorage.video = await Hive.openBox('video', bytes: Uint8List(0));
    GStorage.userInfo = await Hive.openBox('user', bytes: Uint8List(0));
    await Accounts.init();
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  setUp(() async {
    Get.testMode = true;
    await GStorage.setting.clear();
    Get.put(AccountService());
  });

  tearDown(Get.reset);

  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  final sidebar = find.byType(WindowsSettingsSidebar);
  Finder tooltip(String message) => find.byWidgetPredicate(
    (widget) => widget is Tooltip && widget.message == message,
  );
  Finder category(String label) =>
      find.descendant(of: sidebar, matching: find.text(label));

  Future<void> start(
    WidgetTester tester, {
    Brightness mode = Brightness.dark,
  }) async {
    // In the desktop app Escape is handled before a focused TextField.
    FocusManager.instance.addEarlyKeyEventHandler(onAppKeyEvent);
    addTearDown(
      () => FocusManager.instance.removeEarlyKeyEventHandler(onAppKeyEvent),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1167, 780);
    addTearDown(tester.view.reset);
    final (light, dark) = MyApp.getAllTheme();
    ThemeUtils.themeMode = mode == Brightness.dark
        ? ThemeMode.dark
        : ThemeMode.light;
    await tester.pumpWidget(
      GetMaterialApp(
        theme: light,
        darkTheme: dark,
        themeMode: ThemeUtils.themeMode,
        navigatorObservers: [FlutterSmartDialog.observer],
        builder: FlutterSmartDialog.init(
          builder: (context, child) => WindowsControls(
            child: BackDetector(onBack: onAppBack, child: child!),
          ),
        ),
        getPages: Routes.getPages
            .where(
              (page) =>
                  page.name == '/loginPage' ||
                  page.name == '/setting' ||
                  page.name == '/settingsSearch',
            )
            .toList(),
        home: const _TestHome(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> settings(
    WidgetTester tester, {
    Brightness mode = Brightness.dark,
  }) async {
    await start(tester, mode: mode);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.byType(WindowsSettings), findsOneWidget);
    expect(find.byType(p.NavigationSidebar), findsOneWidget);
    expect(find.text('液态玻璃'), findsOneWidget);
  }

  testWidgets('All sidebar destinations render with real page builders', (
    tester,
  ) async {
    await settings(tester);
    for (final type in SettingType.values) {
      final menu = category(type.title);
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(
        tester.widget<WindowsSettings>(find.byType(WindowsSettings)).selected,
        type,
      );
      expect(tester.takeException(), isNull, reason: type.title);
    }
  }, variant: windows);

  testWidgets('Hover, open a theme editor, then back out one level at a time', (
    tester,
  ) async {
    await settings(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(category('弹幕设置')));
    await mouse.moveTo(tester.getCenter(category('其它设置')));
    await tester.pumpAndSettle();
    await mouse.removePointer();
    await tester.tap(find.text('应用主题'));
    await tester.pumpAndSettle();
    expect(find.text('选择应用主题'), findsOneWidget);
    expect(sidebar, findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/setting');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(sidebar, findsNothing);
    expect(find.text('当前首页'), findsOneWidget);
  }, variant: windows);

  testWidgets(
    'Switching categories restores scroll; compact panes can be expanded',
    (tester) async {
      await settings(tester);
      final target = find.byKey(
        const PageStorageKey<SettingType>(SettingType.styleSetting),
      );
      await tester.drag(target, const Offset(0, -375));
      await tester.pumpAndSettle();
      final last = tester.getTopLeft(find.text('默认启动页')).dy;
      await tester.tap(category('播放器设置'));
      await tester.pumpAndSettle();
      await tester.tap(category('外观设置'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('默认启动页')).dy, closeTo(last, .1));
      await tester.tapAt(tester.getTopLeft(sidebar) + const Offset(24, 32));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 48);
      await tester.tapAt(tester.getTopLeft(sidebar) + const Offset(24, 32));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 220);
      tester.view.physicalSize = const Size(610, 780);
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebar).width, 48);
      await tester.tapAt(tester.getTopLeft(sidebar) + const Offset(24, 32));
      await tester.pumpAndSettle();
      await tester.tap(find.text('隐私设置').last);
      await tester.pumpAndSettle();
      expect(find.text('黑名单管理'), findsOneWidget);
    },
    variant: windows,
  );

  testWidgets(
    'Empty tab preferences recover without replacing a custom order',
    (
      tester,
    ) async {
      await GStorage.setting.put(SettingBoxKey.tabBarSort, <int>[]);
      final restored = HomeController()..setTabConfig();
      addTearDown(restored.dispose);
      expect(restored.tabs, HomeTabType.values);
      expect(restored.tabController.length, HomeTabType.values.length);
      await GStorage.setting.put(SettingBoxKey.tabBarSort, [
        HomeTabType.hot.index,
        HomeTabType.live.index,
      ]);
      final custom = HomeController()..setTabConfig();
      addTearDown(custom.dispose);
      expect(custom.tabs, [HomeTabType.hot, HomeTabType.live]);
      expect(custom.tabController.index, 0);
    },
    variant: windows,
  );

  testWidgets('Editors prevent an empty home or navigation list', (
    tester,
  ) async {
    await settings(tester);
    for (final title in ['首页标签页', 'Navbar编辑']) {
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      final boxes = find.byType(p.Checkbox);
      expect(boxes, findsWidgets);
      final save = find.widgetWithText(TextButton, '保存');
      for (var i = 0; i < boxes.evaluate().length; i++) {
        await tester.tap(boxes.at(i));
        await tester.pumpAndSettle();
      }
      expect(tester.widget<TextButton>(save).onPressed, isNull);
      expect(find.text('至少保留一项才能保存'), findsOneWidget);
      await tester.tap(boxes.first);
      await tester.pumpAndSettle();
      expect(tester.widget<TextButton>(save).onPressed, isNotNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(Get.currentRoute, '/setting');
    }
  }, variant: windows);

  testWidgets(
    'Save a navigation choice and return through the app back handler',
    (
      tester,
    ) async {
      await start(tester);
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Navbar编辑'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('动态').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '保存'));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      final nextLaunch = MainController()..setNavBarConfig();
      expect(nextLaunch.navigationBars, [
        NavigationBarType.home,
        NavigationBarType.mine,
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(Get.currentRoute, '/setting');
      await tester.tap(find.text('Navbar编辑'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<p.Checkbox>(find.byType(p.Checkbox))
            .map((e) => e.value),
        [true, true, false],
      );
      final back = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: kBackMouseButton,
      );
      await back.down(const Offset(580, 420));
      await back.up();
      await tester.pumpAndSettle();
      expect(Get.currentRoute, '/setting');
      expect(sidebar, findsOneWidget);
    },
    variant: windows,
  );

  testWidgets('The right-side tab editor supports drag reorder and hide', (
    tester,
  ) async {
    await settings(tester);
    await tester.tap(find.text('首页标签页'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('drag-0')),
      const Offset(0, 122),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('直播')).dy,
      greaterThan(tester.getTopLeft(find.text('推荐')).dy),
    );
    final first = find.byType(p.Checkbox).first;
    expect(tester.widget<p.Checkbox>(first).value, isTrue);
    await tester.tap(find.text('推荐'));
    await tester.pumpAndSettle();
    expect(tester.widget<p.Checkbox>(first).value, isFalse);
    tester.view.physicalSize = const Size(600, 750);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('首页标签页编辑')).dx, lessThan(210));
  }, variant: windows);

  testWidgets('Ctrl+F opens real search and a result opens another detail', (
    tester,
  ) async {
    await settings(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/settingsSearch');
    await tester.enterText(find.byType(TextField), '首页标签页');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('首页标签页').last);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/barSetting');
    expect(find.text('首页标签页编辑'), findsOneWidget);
    await tester.tap(category('评论设置'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/setting');
    expect(find.text('显示视频评论'), findsOneWidget);
  }, variant: windows);

  Future<void> searchSettings(WidgetTester tester, String text) async {
    await tester.tap(tooltip('搜索设置  Ctrl+F'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), text);
  }

  testWidgets('Clearing search immediately cancels a pending result', (
    tester,
  ) async {
    await settings(tester);
    await searchSettings(tester, '首页标签页');
    await tester.tap(find.byIcon(Icons.clear).last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('输入关键词搜索设置'), findsOneWidget);
    expect(find.text('首页标签页'), findsOneWidget); // Only the covered page.
  }, variant: windows);

  testWidgets('Changing a switch in search also updates its original row', (
    tester,
  ) async {
    await settings(tester);
    await searchSettings(tester, '液态玻璃');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('液态玻璃').last);
    await tester.pumpAndSettle();
    expect(GStorage.setting.get(SettingBoxKey.windowsGlass), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/setting');
    expect(p.LiquidGlassScope.of(tester.element(sidebar)), isFalse);
    final glass = find.byWidgetPredicate(
      (w) => w is SetSwitchItem && w.setKey == SettingBoxKey.windowsGlass,
    );
    final toggle = find.descendant(of: glass, matching: find.byType(p.Switch));
    expect(tester.widget<p.Switch>(toggle).value, isFalse);
    await tester.tap(find.text('液态玻璃'));
    await tester.pumpAndSettle();
    expect(GStorage.setting.get(SettingBoxKey.windowsGlass), isTrue);
  }, variant: windows);

  testWidgets(
    'Switch between both layouts through the real settings searches',
    (
      tester,
    ) async {
      await settings(tester);
      await searchSettings(tester, 'PrismUI');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PrismUI 控件').last);
      await tester.pumpAndSettle();
      expect(GStorage.setting.get(SettingBoxKey.windowsPrism), isFalse);
      expect(sidebar, findsNothing);
      expect(Get.currentRoute, '/setting');
      expect(find.byType(TextField), findsNothing);
      expect(find.text('外观设置'), findsWidgets);
      await tester.tap(find.text(' 搜索'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'PrismUI');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PrismUI 控件').last);
      await tester.pumpAndSettle();
      expect(GStorage.setting.get(SettingBoxKey.windowsPrism), isTrue);
      expect(Get.currentRoute, '/setting');
      expect(sidebar, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: windows,
  );

  testWidgets('Dock sign-in opens the real login form from Mine', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(find.text('当前我的'), findsOneWidget);
    await tester.tap(find.text('点击登录'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/loginPage');
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
    Get.back();
    await tester.pumpAndSettle();
    expect(find.text('当前我的'), findsOneWidget);
  }, variant: windows);

  test('Hiding Mine keeps the offline account entry accessible', () {
    final controller = MainController()
      ..navigationBars = [NavigationBarType.home];
    final entry = windowsDockAccount(controller);
    expect(entry.label, '我的');
    expect(entry.open, controller.toMinePage);
  });

  testWidgets('Dock keeps the configured tabs, activation and compact search', (
    tester,
  ) async {
    await start(tester);
    expect(find.byType(WindowsGlass), findsOneWidget);
    await tester.tap(find.text('动态'));
    await tester.pumpAndSettle();
    expect(find.text('当前动态'), findsOneWidget);
    await tester.tap(find.text('收起侧栏'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WindowsGlass)).width, 62);
    await tester.tap(tooltip('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('正在搜索'), findsOneWidget);
    tester.view.physicalSize = const Size(490, 285);
    await tester.pumpAndSettle();
    await tester.ensureVisible(tooltip('设置'));
    await tester.pumpAndSettle();
    await tester.tap(tooltip('设置'));
    await tester.pumpAndSettle();
    expect(sidebar, findsOneWidget);
  }, variant: windows);

  testWidgets('Every original setting is represented once in its category', (
    tester,
  ) async {
    await settings(tester);
    for (final type in SettingType.values) {
      expect(category(type.title), findsOneWidget);
      if (type == SettingType.webdavSetting || type == SettingType.about) {
        continue;
      }
      final models = type.settings;
      final groups = groupWindowsSettings(type, models);
      expect(
        groups.expand((group) => group.items),
        unorderedEquals(models),
        reason: type.title,
      );
    }
    await tester.tap(category('隐私设置'));
    await tester.pumpAndSettle();
    expect(find.text('切换账号'), findsOneWidget);
    expect(find.text('黑名单管理'), findsOneWidget);
    expect(find.text('退出登录'), findsNothing);
  }, variant: windows);

  testWidgets(
    'Named right detail keeps sidebar clickable and passes arguments',
    (tester) async {
      await settings(tester);
      final rail = tester.getRect(sidebar);
      await tester.tap(find.text('首页标签页'));
      await tester.pumpAndSettle();
      expect(find.text('首页标签页编辑'), findsOneWidget);
      expect(tester.getRect(sidebar), rail);
      expect(
        tester.getTopLeft(find.text('首页标签页编辑')).dx,
        greaterThan(rail.right),
      );
      await tester.tap(category('弹幕设置'));
      await tester.pumpAndSettle();
      expect(find.text('首页标签页编辑'), findsNothing);
      expect(find.text('弹幕开关'), findsOneWidget);
      await tester.tap(find.text('合并弹幕'));
      await tester.pumpAndSettle();
      expect(tester.getRect(sidebar), rail);
      expect(find.text('启用合并弹幕'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('弹幕开关'), findsOneWidget);
      expect(Get.currentRoute, '/setting');
    },
    variant: windows,
  );

  testWidgets(
    'Glass and original UI can be switched live without losing the route',
    (tester) async {
      await settings(tester, mode: Brightness.light);
      expect(p.LiquidGlassScope.of(tester.element(sidebar)), isTrue);
      await tester.tap(find.text('液态玻璃'));
      await tester.pumpAndSettle();
      expect(GStorage.setting.get(SettingBoxKey.windowsGlass), isFalse);
      expect(p.LiquidGlassScope.of(tester.element(sidebar)), isFalse);
      await tester.tap(find.text('PrismUI 控件'));
      await tester.pumpAndSettle();
      expect(sidebar, findsNothing);
      expect(Get.currentRoute, '/setting');
      expect(find.text('外观设置'), findsWidgets);
      await GStorage.setting.put(SettingBoxKey.windowsPrism, true);
      await tester.pumpAndSettle();
      expect(sidebar, findsOneWidget);
      expect(p.LiquidGlassScope.of(tester.element(sidebar)), isFalse);
    },
    variant: windows,
  );
}

class _TestHome extends StatefulWidget {
  const _TestHome();
  @override
  State<_TestHome> createState() => _TestHomeState();
}

class _TestHomeState extends State<_TestHome> {
  int index = 0;
  bool search = false;
  late final controller = MainController()..setNavBarConfig();
  @override
  Widget build(BuildContext context) {
    const tabs = NavigationBarType.values;
    final account = windowsDockAccount(controller);
    final label = tabs[index].label;
    return Scaffold(
      body: Row(
        children: [
          WindowsDock(
            destinations: [
              for (final (i, tab) in tabs.indexed)
                (
                  label: tab.label,
                  icon: i == index ? tab.selectIcon : tab.icon,
                ),
            ],
            selectedIndex: index,
            onSelected: (i) => setState(() => index = i),
            account: const Icon(Icons.account_circle),
            accountLabel: account.label,
            onAccount: account.open,
            onMessages: () {},
            messages: const Icon(Icons.mail_outline),
            onSearch: () => setState(() => search = true),
            onSettings: () => openSettings(context),
          ),
          Expanded(child: Center(child: Text(search ? '正在搜索' : '当前$label'))),
        ],
      ),
    );
  }
}
