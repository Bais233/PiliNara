import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

/// A clipped pane. The Windows runner uses Skia, where Prism supplies the rim
/// and tint and a backdrop filter supplies the frost instead of an Impeller lens.
class WindowsGlass extends StatelessWidget {
  const WindowsGlass({
    super.key,
    required this.child,
    this.radius = 28,
    this.panel = false,
  });

  final Widget child;
  final double radius;
  final bool panel;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final glass = prism.LiquidGlassScope.of(context);
    final base = dark ? const Color(0xff16181b) : const Color(0xfffafbfe);
    final corners = BorderRadius.circular(radius);
    final shadow = BoxShadow(
      color: Colors.black.withValues(alpha: dark ? .27 : .095),
      offset: const Offset(0, 5),
      blurRadius: panel ? 20 : 16,
      spreadRadius: -3,
    );
    final canRefract = ImageFilter.isShaderFilterSupported;
    final motion = !MediaQuery.disableAnimationsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [shadow],
        border: Border.all(
          width: .7,
          color: (dark ? Colors.white : Colors.black).withValues(alpha: .09),
        ),
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          enabled: glass && !canRefract,
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: prism.LiquidGlass(
            borderRadius: corners,
            steadyFrost: true,
            style: prism.LiquidGlassStyle(
              tint: base.withValues(
                alpha: glass ? (panel ? .71 : .61) - (canRefract ? 0 : .2) : 1,
              ),
              blur: glass ? 11 : 0,
              refraction: glass ? 32 : 0,
              saturation: glass ? 1.22 : 1,
              bevel: 12,
              rimWidth: 1.2,
              rim: glass ? (panel ? .22 : .42) : 0,
              hairline: glass && !dark ? .3 : 0,
            ),
            child: _GlassLight(
              enabled: motion && glass,
              corners: corners,
              dark: dark,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Windows Skia renders Prism's frosted fallback. Keep the highlight on a
/// separate layer so moving the mouse does not rebuild the sidebar or blur.
class _GlassLight extends StatefulWidget {
  const _GlassLight({
    required this.enabled,
    required this.corners,
    required this.dark,
    required this.child,
  });

  final bool enabled;
  final BorderRadius corners;
  final bool dark;
  final Widget child;

  @override
  State<_GlassLight> createState() => _GlassLightState();
}

class _GlassLightState extends State<_GlassLight> {
  final _pointer = ValueNotifier<Offset?>(null);

  @override
  void dispose() {
    _pointer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      opaque: false,
      onEnter: widget.enabled
          ? (event) => _pointer.value = event.localPosition
          : null,
      onHover: widget.enabled
          ? (event) => _pointer.value = event.localPosition
          : null,
      onExit: (_) => _pointer.value = null,
      child: Stack(
        children: [
          widget.child,
          if (widget.enabled)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _Gloss(_pointer, widget.corners, widget.dark),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Gloss extends CustomPainter {
  _Gloss(this.pointer, this.corners, this.dark) : super(repaint: pointer);
  final ValueNotifier<Offset?> pointer;
  final BorderRadius corners;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final point = pointer.value;
    if (point == null || size.isEmpty) return;
    final rect = Offset.zero & size;
    final bounds = corners.toRRect(rect.deflate(.6));
    final light = Rect.fromCircle(center: point, radius: 118);
    final color = dark ? Colors.white : const Color(0xff95b8ec);
    final glow = Paint();
    for (final rim in [false, true]) {
      glow
        ..style = rim ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = 1.2
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: rim ? .62 : (dark ? .065 : .16)),
            color.withValues(alpha: 0),
          ],
        ).createShader(light);
      canvas.drawRRect(bounds, glow);
    }
  }

  @override
  bool shouldRepaint(_Gloss old) =>
      old.pointer != pointer || old.corners != corners || old.dark != dark;
}
