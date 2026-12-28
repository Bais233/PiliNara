import 'package:material_ui/material_ui.dart';

/// Apply the group colors only inside settings, including pushed editors.
ThemeData windowsSettingsTheme(ThemeData theme) {
  final dark = theme.brightness == Brightness.dark;
  final background = dark ? Colors.black : const Color(0xfff2f2f7);
  final secondary = dark ? const Color(0xffbdc3ca) : const Color(0xff626771);
  return theme.copyWith(
    appBarTheme: theme.appBarTheme.copyWith(
      backgroundColor: background,
      toolbarHeight: 68,
      elevation: 0,
      titleTextStyle: theme.textTheme.titleLarge!.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -.2,
        color: theme.colorScheme.onSurface,
      ),
    ),
    cardTheme: theme.cardTheme.copyWith(
      color: dark ? const Color(0xff191b1c) : Colors.white,
      margin: EdgeInsets.zero,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    canvasColor: background,
    scaffoldBackgroundColor: background,
    colorScheme: theme.colorScheme.copyWith(
      surface: background,
      outline: secondary,
    ),
    textTheme: theme.textTheme.copyWith(
      titleMedium: theme.textTheme.titleMedium!.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        height: 1.35,
      ),
      labelMedium: theme.textTheme.labelMedium!.copyWith(
        fontSize: 12.5,
        height: 1.34,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
    ),
    listTileTheme: theme.listTileTheme.copyWith(
      minTileHeight: 50,
      minVerticalPadding: 9,
      horizontalTitleGap: 12,
      minLeadingWidth: 22,
      iconColor: secondary,
      titleTextStyle: theme.textTheme.titleMedium!.copyWith(fontSize: 15),
      subtitleTextStyle: theme.textTheme.labelMedium!.copyWith(
        fontSize: 12.5,
        color: secondary,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      visualDensity: VisualDensity.standard,
    ),
  );
}
