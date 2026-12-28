import 'package:material_ui/material_ui.dart';

import '../desktop_font.dart';

String withKeys(String label, String keys) =>
    isLinuxDesktop ? '$label ($keys)' : label;

/// Two rings, because the outer one disappears on a filled control.
class FocusOutline extends StatelessWidget {
  const FocusOutline({
    super.key,
    required this.focused,
    this.radius = 4,
    required this.child,
  });

  final bool focused;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      foregroundPainter: focused
          ? _FocusRings(colors.onSurface, colors.surface, radius)
          : null,
      child: child,
    );
  }
}

class _FocusRings extends CustomPainter {
  const _FocusRings(this.outer, this.inner, this.radius);

  final Color outer;
  final Color inner;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    void ring(double inset, double width, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(inset),
        Radius.circular(radius),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
    ring(1.5, 3, outer);
    ring(4, 2, inner);
  }

  @override
  bool shouldRepaint(_FocusRings old) =>
      outer != old.outer || inner != old.inner || radius != old.radius;
}
