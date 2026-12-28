import 'dart:math' as math;

import 'package:PiliPlus/models/common/dynamic/dynamic_badge_mode.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as prism;

// Prism uses 24-unit path glyphs for both the outline and the moving lens.
const _icons = <NavigationBarType, icons.Glyph>{
  .home: icons.Glyph([
    icons.GlyphPath('M3 10L12 3L21 10V19Q21 21 19 21H15V14H9V21H5Q3 21 3 19Z'),
  ]),
  .dynamics: icons.Glyph([
    icons.GlyphBox(2.5, 6, 21.5, 20.5, 4.5),
    icons.GlyphPath('M8 2L12 6L16 2', role: icons.GlyphRole.line),
    icons.GlyphPath('M8 12V15M16 12V15', role: icons.GlyphRole.detail),
  ]),
  .mine: icons.Glyph([
    icons.GlyphCircle(12, 7, 4.4),
    icons.GlyphPath(
      'M3.5 20C3.5 11.5 20.5 11.5 20.5 20Q20.5 21 19 21H5Q3.5 21 3.5 20Z',
    ),
  ]),
};

/// Retains the user's destinations, order, unread counter and tab controller.
/// Settings opens a route, never a fourth page in the original PageView.
class AndroidDock extends StatefulWidget {
  const AndroidDock({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSettings,
    required this.badgeMode,
    required this.unread,
  });

  final List<NavigationBarType> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onSettings;
  final DynamicBadgeMode badgeMode;
  final int unread;

  @override
  State<AndroidDock> createState() => _AndroidDockState();
}

class _AndroidDockState extends State<AndroidDock> {
  // Prism commits a change of destination, but doesn't notify on a re-tap.
  // Its raw pointer listener runs before its parent. Forward a stationary
  // re-tap once so PiliNara's return-to-top and refresh actions still work.
  PointerDownEvent? _tap;

  void _select(int index) {
    _tap = null;
    widget.onSelected(index);
  }

  void _end(PointerUpEvent event) {
    final tap = _tap;
    _tap = null;
    if (tap != null &&
        tap.pointer == event.pointer &&
        (tap.position - event.position).distance < 10) {
      widget.onSelected(widget.selectedIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = widget.destinations;
    final dyn = tabs.indexOf(NavigationBarType.dynamics);
    final glass = prism.LiquidGlassScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final height = prism.NavigationDock.heightOf(context);
    final dark = colors.brightness == Brightness.dark;
    final badge = dyn >= 0 && widget.unread > 0 && widget.badgeMode != .hidden;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 8, 12, bottom + 10),
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: tabs.length * 88.0 + 8),
                  child: _Surface(
                    glass: glass,
                    dark: dark,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Listener(
                          onPointerDown: (event) => _tap = event,
                          onPointerCancel: (_) => _tap = null,
                          onPointerMove: (event) {
                            if (_tap case final tap?) {
                              if ((tap.position - event.position).distance >=
                                  10) {
                                _tap = null;
                              }
                            }
                          },
                          onPointerUp: _end,
                          child: prism.FloatingNavigationBar(
                            destinations: [
                              for (final tab in tabs)
                                prism.NavigationDockDestination(
                                  glyph: _icons[tab]!,
                                  label: tab.label,
                                ),
                            ],
                            selectedIndex: widget.selectedIndex,
                            onSelected: _select,
                          ),
                        ),
                        if (badge)
                          IgnorePointer(
                            child: Row(
                              children: [
                                for (var i = 0; i < tabs.length; i++)
                                  Expanded(
                                    child: i == dyn
                                        ? Align(
                                            alignment: const Alignment(
                                              .65,
                                              -.83,
                                            ),
                                            child: Semantics(
                                              label: '动态未读 ${widget.unread}',
                                              child: Badge(
                                                label:
                                                    widget.badgeMode == .number
                                                    ? Text(
                                                        widget.unread > 99
                                                            ? '99+'
                                                            : widget.unread
                                                                  .toString(),
                                                      )
                                                    : null,
                                              ),
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox.square(
                dimension: math.min(height, 56),
                child: _Surface(
                  glass: glass,
                  dark: dark,
                  child: IconButton(
                    tooltip: '设置',
                    onPressed: widget.onSettings,
                    icon: const Icon(Icons.settings_outlined, size: 26),
                    style: IconButton.styleFrom(
                      backgroundColor: glass
                          ? Colors.transparent
                          : colors.surfaceContainerHigh,
                      foregroundColor: colors.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Static contrast under Prism's transparent pill keeps tab text legible
/// above bright covers on Skia, without a full-screen blur or capture.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.glass,
    required this.dark,
    required this.child,
  });

  final bool glass;
  final bool dark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tint = dark ? const Color(0xff191b1e) : const Color(0xfffafbff);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: BorderSide(
            width: .8,
            color: glass
                ? Colors.white.withValues(alpha: dark ? .29 : .9)
                : Colors.transparent,
          ),
        ),
        gradient: glass
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tint.withValues(alpha: .93),
                  tint.withValues(alpha: .76),
                ],
              )
            : null,
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .26 : .12),
            offset: const Offset(0, 4),
            blurRadius: 14,
            spreadRadius: -2,
          ),
        ],
      ),
      child: child,
    );
  }
}
