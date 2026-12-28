import 'dart:io';

import 'package:PiliPlus/common/widgets/main_layout.dart';
import 'package:PiliPlus/common/widgets/windows_prism.dart';
import 'package:PiliPlus/main.dart' show MyApp, PrismControls;
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/main/android_dock.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/setting/android_settings.dart';
import 'package:PiliPlus/pages/setting/windows_routes.dart';
import 'package:PiliPlus/pages/setting/windows_sections.dart';
import 'package:PiliPlus/pages/setting/windows_settings.dart';
import 'package:PiliPlus/router/app_pages.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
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
    directory = await Directory.systemTemp.createTemp('pilinara_phone_');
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

  final android = TargetPlatformVariant.only(TargetPlatform.android);
  final bar = find.byType(p.FloatingNavigationBar);
  final mobile = find.byType(AndroidSettingsPage);
  final settings = find.byTooltip('设置');
  final calls = <int>[];

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    ThemeMode mode = ThemeMode.dark,
    List<NavigationBarType> tabs = NavigationBarType.values,
    int count = 6,
  }) async {
    calls.clear();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    const insets = FakeViewPadding(top: 24, bottom: 48);
    tester.view.viewPadding = insets;
    tester.view.padding = insets;
    addTearDown(tester.view.reset);
    final (light, dark) = MyApp.getAllTheme();
    ThemeUtils.themeMode = mode;
    var index = 0;
    await tester.pumpWidget(
      GetMaterialApp(
        theme: light,
        darkTheme: dark,
        themeMode: mode,
        navigatorObservers: [FlutterSmartDialog.observer],
        builder: FlutterSmartDialog.init(
          builder: (context, child) =>
              PrismControls(androidSdk: 28, child: child!),
        ),
        getPages: Routes.getPages
            .where(
              (route) => const {
                '/setting',
                '/settingsSearch',
                '/barSetting',
                '/fontSetting',
                '/colorSetting',
              }.contains(route.name),
            )
            .toList(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, update) {
              if (!WindowsPrism.mobileOf(context)) {
                return TextButton(
                  onPressed: () => openSettings(context),
                  child: const Text('原版'),
                );
              }
              return MainLayout(
                sideBar: null,
                body: const SizedBox.expand(),
                bottomNav: AndroidDock(
                  destinations: tabs,
                  selectedIndex: index,
                  onSelected: (i) {
                    calls.add(i);
                    update(() => index = i);
                  },
                  onSettings: () => openSettings(context),
                  badgeMode: .number,
                  unread: count,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Touch selects once, re-taps refresh, dragging and unread badge work',
    (tester) async {
      await start(tester, size: const Size(320, 600));
      expect(bar, findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      final rect = tester.getRect(bar);
      expect(rect.bottom, lessThanOrEqualTo(600 - 48 - 8));
      expect(rect.width / 3, greaterThan(48));
      expect(tester.getSize(settings).height, greaterThanOrEqualTo(48));
      expect(WindowsPrism.enabledOf(tester.element(bar)), isFalse);
      expect(p.LiquidGlassScope.of(tester.element(bar)), isTrue);
      expect(
        tester
            .widget<p.LiquidGlassHost>(find.byType(p.LiquidGlassHost))
            .enabled,
        isFalse,
      );
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(calls, [1]);
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(calls, [1, 1]);
      await tester.dragFrom(rect.center, Offset(rect.width / 3, 0));
      await tester.pumpAndSettle();
      expect(calls, [1, 1, 2]);
      expect(tester.takeException(), isNull);
    },
    variant: android,
  );

  testWidgets(
    'A single configured tab keeps settings reachable without a phantom badge',
    (tester) async {
      await start(tester, tabs: const [.home], mode: ThemeMode.light);
      expect(find.text('6'), findsNothing);
      await tester.tapAt(tester.getCenter(bar));
      await tester.pumpAndSettle();
      expect(calls, [0]);
      await tap(tester, settings);
      expect(Get.currentRoute, '/setting');
      expect(find.byType(WindowsSettings), findsNothing);
      expect(mobile, findsOneWidget);
      await back(tester);
      expect(bar, findsOneWidget);
    },
    variant: android,
  );

  testWidgets(
    'Every category uses the real page and Android back returns one level',
    (tester) async {
      await start(tester, size: const Size(320, 600));
      await tap(tester, settings);
      const order = <SettingType>[
        .styleSetting,
        .privacySetting,
        .videoSetting,
        .playSetting,
        .dmSetting,
        .recommendSetting,
        .dynamicsSetting,
        .replySetting,
        .extraSetting,
        .webdavSetting,
        .about,
      ];
      expect(order, unorderedEquals(SettingType.values));
      for (final type in order) {
        final tile = find.byKey(ValueKey(type));
        await tester.scrollUntilVisible(
          tile,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tap(tester, tile);
        if (type != SettingType.webdavSetting && type != SettingType.about) {
          final list = find.byType(WindowsSettingsList);
          expect(tester.widget<WindowsSettingsList>(list).type, type);
          final scrollable = find
              .descendant(
                of: list,
                matching: find.byType(Scrollable),
              )
              .first;
          final position = tester.state<ScrollableState>(scrollable).position;
          for (var n = 0; n < 60 && position.extentAfter > 0; n++) {
            position.jumpTo(
              (position.pixels + 350).clamp(0, position.maxScrollExtent),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: type.title);
          }
          expect(position.extentAfter, 0, reason: type.title);
        }
        expect(find.byType(WindowsSettings), findsNothing);
        expect(tester.takeException(), isNull, reason: type.title);
        await back(tester);
        expect(Get.currentRoute, '/setting');
      }
    },
    variant: android,
  );

  testWidgets(
    'Appearance switches keep the navigator and persist independently of Windows',
    (tester) async {
      await start(tester, size: const Size(320, 600));
      await tap(tester, settings);
      await tap(tester, find.text('外观设置'));
      final nav = Get.key.currentState;
      await tap(tester, find.text('液态玻璃'));
      expect(GStorage.setting.get(SettingBoxKey.androidGlass), false);
      expect(GStorage.setting.get(SettingBoxKey.windowsGlass), isNull);
      expect(p.LiquidGlassScope.of(tester.element(mobile)), isFalse);
      await tap(tester, find.text('PrismUI 控件'));
      expect(GStorage.setting.get(SettingBoxKey.androidPrism), false);
      expect(mobile, findsNothing);
      expect(Get.key.currentState, same(nav));
      expect(find.text('外观设置'), findsOneWidget);
      await back(tester);
      await back(tester);
      expect(find.text('原版'), findsOneWidget);
      await tap(tester, find.text('原版'));
      await tap(tester, find.text(' 搜索'));
      await tester.enterText(find.byType(TextField), 'PrismUI 控件');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tap(tester, find.text('PrismUI 控件').last);
      expect(Get.currentRoute, '/setting');
      expect(mobile, findsOneWidget);
      await back(tester);
      expect(bar, findsOneWidget);
      expect(p.LiquidGlassScope.of(tester.element(bar)), isFalse);
      expect(GStorage.setting.get(SettingBoxKey.windowsPrism), isNull);
    },
    variant: android,
  );

  testWidgets(
    'Settings search opens the real navigation editor and the next launch honors edits',
    (tester) async {
      await start(tester, mode: ThemeMode.light);
      await tap(tester, settings);
      await tap(tester, find.text('搜索设置'));
      await tester.enterText(find.byType(TextField), 'Navbar');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Navbar编辑'));
      expect(Get.currentRoute, '/barSetting');
      await tap(tester, find.text('动态'));
      await tap(tester, find.text('我的'));
      await tap(tester, find.text('首页'));
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '保存'))
            .onPressed,
        isNull,
      );
      await tap(tester, find.text('我的'));
      await tap(tester, find.text('首页'));
      await tap(tester, find.text('保存'));
      final controller = MainController()..setNavBarConfig();
      expect(controller.navigationBars, [
        NavigationBarType.home,
        NavigationBarType.mine,
      ]);
      await back(tester);
      expect(Get.currentRoute, '/settingsSearch');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    },
    variant: android,
  );

  testWidgets(
    'API 28 keeps navigation keys visible across the keyboard and pushed routes',
    (tester) async {
      await start(tester, mode: ThemeMode.light);
      void expectBar(Color color, Brightness icons) {
        final style = SystemChrome.latestStyle!;
        expect(style.systemNavigationBarColor, color);
        expect(style.systemNavigationBarIconBrightness, icons);
      }

      expectBar(Colors.white, Brightness.dark);
      await tap(tester, settings);
      await tap(tester, find.text('搜索设置'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      expectBar(Colors.black, Brightness.light);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expectBar(Colors.white, Brightness.dark);
      await back(tester);
      Get.changeThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      expectBar(Colors.black, Brightness.light);
      await tap(tester, find.text('外观设置'));
      expectBar(Colors.black, Brightness.light);
    },
    variant: android,
  );

  testWidgets('Rotation does not change a phone category into a desktop pane', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, settings);
    tester.view.physicalSize = const Size(740, 360);
    await tester.pumpAndSettle();
    await tap(tester, find.text('外观设置'));
    expect(mobile, findsOneWidget);
    expect(find.byType(WindowsSettingsPane), findsNothing);
    await back(tester);
    expect(find.text('搜索设置'), findsOneWidget);
  }, variant: android);
}
