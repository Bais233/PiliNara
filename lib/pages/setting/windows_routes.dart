import 'package:PiliPlus/common/widgets/windows_prism.dart';
import 'package:PiliPlus/pages/setting/windows_theme.dart';
import 'package:PiliPlus/router/app_pages.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// Use the registered builders and GetPageRoute so that Get.arguments,
/// observers and controller lifetimes are the same as in the original routes.
Future<void> openSettings(BuildContext context) async {
  if (!WindowsPrism.enabledOf(context)) {
    await Get.toNamed('/setting', preventDuplicates: false);
    return;
  }
  await Navigator.of(context).push(
    _SettingsRoute(
      name: '/setting',
      page: _page('/setting'),
    ),
  );
}

Widget Function() _page(String name) =>
    Routes.getPages.firstWhere((entry) => entry.name == name).page;

/// Only tiles under the desktop settings pane open in the right column.
/// The same models also appear in other, full-screen pages.
class WindowsSettingsPane extends InheritedWidget {
  const WindowsSettingsPane({
    super.key,
    required this.expanded,
    required super.child,
  });

  final ValueListenable<bool> expanded;

  static const breakpoint = 720.0;
  static const inset = 10.0;
  static const expandedWidth = 220.0;
  static const compactWidth = 48.0;

  static WindowsSettingsPane? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WindowsSettingsPane>();

  // Phones share the sections and editors but never the desktop Navigator.
  static bool grouped(BuildContext context) =>
      of(context) != null || WindowsPrism.mobileOf(context);

  static Widget mobileTheme(BuildContext context, Widget page) {
    if (!WindowsPrism.mobileOf(context)) return page;
    final theme = windowsSettingsTheme(Theme.of(context));
    return Theme(
      data: theme.copyWith(
        appBarTheme: theme.appBarTheme.copyWith(
          toolbarHeight: 56,
          centerTitle: false,
          scrolledUnderElevation: 0,
        ),
      ),
      child: page,
    );
  }

  @override
  bool updateShouldNotify(WindowsSettingsPane old) => old.expanded != expanded;

  static Future<void> open(
    BuildContext context,
    String name, {
    Object? arguments,
    Widget Function()? page,
  }) async {
    final pane = context.getInheritedWidgetOfExactType<WindowsSettingsPane>();
    if (pane == null) {
      if (page == null) {
        await Get.toNamed(name, arguments: arguments);
      } else {
        await Get.to(page, arguments: arguments);
      }
      return;
    }
    if (ModalRoute.isCurrentOf(context) == false) return;
    await Navigator.of(context).push(
      _SettingsRoute(
        name: name,
        arguments: arguments,
        page: page ?? _page(name),
        expanded: pane.expanded,
      ),
    );
  }
}

class _SettingsRoute extends GetPageRoute<void> {
  _SettingsRoute({
    required String name,
    required Widget Function() page,
    Object? arguments,
    this.expanded,
  }) : super(
         page: page,
         routeName: name,
         settings: RouteSettings(name: name, arguments: arguments),
       );

  final ValueListenable<bool>? expanded;

  @override
  bool get opaque => false;

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 230);

  // A detail page owns only the right pane. The sidebar underneath must
  // remain hit-testable, including its collapse and scrolling controls.
  @override
  Widget buildModalBarrier() =>
      expanded == null ? super.buildModalBarrier() : const SizedBox.shrink();

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final motion = !MediaQuery.disableAnimationsOf(context);
    final progress = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    final isRoot = expanded == null;
    final view = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () =>
            Navigator.of(context).maybePop(),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(autofocus: !isRoot, child: child),
    );
    if (isRoot) {
      return motion ? FadeTransition(opacity: progress, child: view) : view;
    }
    return ValueListenableBuilder<bool>(
      valueListenable: expanded!,
      child: WindowsSettingsPane(
        expanded: expanded!,
        child: ClipRect(
          child: SlideTransition(
            position: Tween<Offset>(
              begin: motion ? const Offset(1, 0) : Offset.zero,
              end: Offset.zero,
            ).animate(progress),
            child: Theme(
              data: windowsSettingsTheme(Theme.of(context)),
              child: Material(child: view),
            ),
          ),
        ),
      ),
      builder: (context, wide, page) {
        final full =
            wide &&
            MediaQuery.widthOf(context) >= WindowsSettingsPane.breakpoint;
        final rail = full
            ? WindowsSettingsPane.expandedWidth
            : WindowsSettingsPane.compactWidth;
        return AnimatedPadding(
          duration: const Duration(milliseconds: 250),
          curve: const Cubic(.2, 0, 0, 1),
          padding: EdgeInsets.only(left: rail + 2 * WindowsSettingsPane.inset),
          child: page,
        );
      },
    );
  }
}
