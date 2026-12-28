import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

/// Shared controls live above the Navigator. The desktop layout remains
/// opt-in so enabling Prism on a phone never creates a desktop side pane.
class WindowsPrism extends StatelessWidget {
  const WindowsPrism({
    super.key,
    required this.enabled,
    required this.child,
    this.glass = true,
    this.androidSdk,
  });

  final int? androidSdk;
  final bool glass;

  final bool enabled;
  final Widget child;

  static _UsePrism? _scopeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_UsePrism>();

  static bool controlsOf(BuildContext context) =>
      _scopeOf(context)?.enabled ?? false;

  static bool enabledOf(BuildContext context) => switch (_scopeOf(context)) {
    _UsePrism(enabled: true, mobile: false) => true,
    _ => false,
  };

  static bool mobileOf(BuildContext context) => switch (_scopeOf(context)) {
    _UsePrism(enabled: true, mobile: true) => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) => prism.ViewScope(
    size: MediaQuery.sizeOf(context),
    isMobile: androidSdk != null,
    child: _UsePrism(
      enabled: enabled,
      mobile: androidSdk != null,
      child: prism.LiquidGlassScope(
        enabled: enabled && glass,
        quality: androidSdk == null ? .ultra : .standard,
        child: prism.LiquidGlassHost(
          // Android 9 and Skia use Prism's painted tint and rim. Never
          // capture the scrolling video feed on these devices.
          enabled:
              enabled &&
              glass &&
              (androidSdk == null || androidSdk! > 28) &&
              ImageFilter.isShaderFilterSupported,
          child: _Palette(child: child),
        ),
      ),
    ),
  );
}

class _UsePrism extends InheritedWidget {
  const _UsePrism({
    required this.enabled,
    required this.mobile,
    required super.child,
  });
  final bool mobile;
  final bool enabled;
  @override
  bool updateShouldNotify(_UsePrism oldWidget) =>
      enabled != oldWidget.enabled || mobile != oldWidget.mobile;
}

/// Map the actual app palette (including dynamic and pure-black themes).
/// Do not replace the app's IconTheme with Prism's platform defaults.
class _Palette extends StatelessWidget {
  const _Palette({required this.child});
  final Widget child;

  static final _base = <Brightness, prism.ColorScheme>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final base = _base.putIfAbsent(
      c.brightness,
      () => prism.ThemeData(brightness: c.brightness).colorScheme,
    );
    final colors = base.copyWith(
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primaryContainer,
      onPrimaryContainer: c.onPrimaryContainer,
      secondary: c.secondary,
      secondaryContainer: c.secondaryContainer,
      onSecondaryContainer: c.onSecondaryContainer,
      surface: c.surface,
      onSurface: c.onSurface,
      onSurfaceVariant: c.onSurfaceVariant,
      surfaceContainer: c.surfaceContainer,
      surfaceContainerLow: c.surfaceContainerLow,
      surfaceContainerHigh: c.surfaceContainerHigh,
      surfaceContainerHighest: c.surfaceContainerHighest,
      surfaceContainerLowest: c.surfaceContainerLowest,
      outline: c.outline,
      outlineVariant: c.outlineVariant,
      shadow: c.shadow,
      inverseSurface: c.inverseSurface,
      onInverseSurface: c.onInverseSurface,
      inversePrimary: c.inversePrimary,
    );
    return prism.Theme(
      data: prism.ThemeData(
        colorScheme: colors,
        scaffoldBackgroundColor: theme.scaffoldBackgroundColor,
        fontFamily: theme.textTheme.bodyMedium?.fontFamily,
        fontFamilyFallback: theme.textTheme.bodyMedium?.fontFamilyFallback,
        tapTargetSize: prism.TapTargetSize.shrinkWrap,
      ),
      child: IconTheme(data: IconTheme.of(context), child: child),
    );
  }
}

// Player sheets may be dark while the rest of the app is light.
Widget _localPalette(BuildContext context, Widget child) {
  final app = prism.ColorScheme.of(context);
  final local = Theme.of(context).colorScheme;
  return app.brightness == local.brightness && app.primary == local.primary
      ? child
      : _Palette(child: child);
}

/// Preserve the original card contents, including nested buttons, context menus
/// and long presses. Prism owns primary activation and keyboard feedback only.
class WinPress extends StatelessWidget {
  const WinPress({
    super.key,
    required this.onTap,
    required this.child,
    this.onLongPress,
    this.onSecondaryTap,
    this.borderRadius,
    this.splashColor,
  });

  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSecondaryTap;
  final BorderRadius? borderRadius;
  final Color? splashColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!WindowsPrism.controlsOf(context)) {
      return InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        onSecondaryTap: onSecondaryTap,
        borderRadius: borderRadius,
        splashColor: splashColor,
        child: child,
      );
    }
    final press = prism.PressRegion(
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius ?? BorderRadius.zero,
      ),
      overlay: prism.PressRegion.pressOverlay,
      child: child,
    );
    if (onLongPress == null && onSecondaryTap == null) return press;
    return GestureDetector(
      onLongPress: onLongPress,
      onSecondaryTap: onSecondaryTap,
      child: press,
    );
  }
}

class WinSwitch extends StatelessWidget {
  const WinSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (!WindowsPrism.controlsOf(context)) {
      return Switch(value: value, onChanged: onChanged);
    }
    // The original switch theme uses zero padding and a 52 x 32 track.
    // Keep the track centered without making narrow settings rows wider.
    return SizedBox(
      width: prism.Switch.trackWidth,
      height: 40,
      child: OverflowBox(
        minWidth: 60,
        maxWidth: 60,
        minHeight: 40,
        maxHeight: 40,
        child: _localPalette(
          context,
          prism.Switch(value: value, onChanged: onChanged),
        ),
      ),
    );
  }
}

class WinCheckbox extends StatelessWidget {
  const WinCheckbox({super.key, required this.value, required this.onChanged});
  final bool? value;
  final ValueChanged<bool?>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (!WindowsPrism.controlsOf(context)) {
      return Checkbox(value: value, onChanged: onChanged);
    }
    final theme = Theme.of(context);
    final target =
        (theme.checkboxTheme.materialTapTargetSize ??
                theme.materialTapTargetSize) ==
            MaterialTapTargetSize.padded
        ? 48.0
        : 40.0;
    final density =
        (theme.checkboxTheme.visualDensity ??
                (theme.useMaterial3
                    ? VisualDensity.standard
                    : theme.visualDensity))
            .baseSizeAdjustment;
    return SizedBox(
      width: target + density.dx,
      height: target + density.dy,
      child: Semantics(
        onTap: onChanged == null ? null : () => onChanged!(value != true),
        child: _localPalette(
          context,
          prism.Checkbox(value: value, onChanged: onChanged),
        ),
      ),
    );
  }
}

class WinSlider extends StatelessWidget {
  const WinSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
    this.onChangeEnd,
  });
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final steps = divisions;
    // Continuous sliders must keep the original 5% arrow-key step, labels
    // and semantics. Prism's continuous controls use a different step size.
    if (!WindowsPrism.controlsOf(context) || steps == null) {
      return Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
      );
    }

    void adjust(int direction) {
      final index = ((value - min) * steps / (max - min)).round();
      final next =
          min + (index + direction).clamp(0, steps) / steps * (max - min);
      if (next != value) {
        onChanged?.call(next);
        onChangeEnd?.call(next);
      }
    }

    final enabled = onChanged != null && min < max;
    Widget slider = prism.Slider(
      value: value,
      min: min,
      max: max,
      divisions: steps,
      label: label,
      onChanged: enabled ? onChanged : null,
      onChangeEnd: onChangeEnd,
    );
    // Prism handles horizontal keys. Keep the other two Windows shortcuts,
    // without consuming vertical arrows when using directional navigation.
    if (enabled &&
        MediaQuery.navigationModeOf(context) == NavigationMode.traditional) {
      slider = CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => adjust(1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => adjust(-1),
        },
        child: slider,
      );
    }
    return _localPalette(
      context,
      _SliderBounds(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(height: 48, child: slider),
        ),
      ),
    );
  }
}

// AlertDialog measures intrinsic widths. Prism uses LayoutBuilder for thumb
// positioning, which cannot answer those queries. Use the original control's
// preferred track and overlay size; actual layout follows the parent's width.
class _SliderBounds extends SingleChildRenderObjectWidget {
  const _SliderBounds({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _SliderRenderBox();
}

class _SliderRenderBox extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 192;
  @override
  double computeMaxIntrinsicWidth(double height) => 192;
  @override
  double computeMinIntrinsicHeight(double width) => 48;
  @override
  double computeMaxIntrinsicHeight(double width) => 48;
}

class WinProgress extends StatelessWidget {
  const WinProgress({super.key, this.value});
  final double? value;

  @override
  Widget build(BuildContext context) => WindowsPrism.controlsOf(context)
      ? _localPalette(context, prism.LinearProgressIndicator(value: value))
      : LinearProgressIndicator(value: value);
}

class WinLoading extends StatelessWidget {
  const WinLoading({super.key, required this.original});
  final Widget original;

  @override
  Widget build(BuildContext context) => WindowsPrism.controlsOf(context)
      ? _localPalette(
          context,
          const prism.ActivityIndicator(size: 40, semanticLabel: '加载中'),
        )
      : original;
}
