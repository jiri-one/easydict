import 'package:material_ui/material_ui.dart';

import '../desktop_font.dart';

class PressOnce extends SingleActivator {
  const PressOnce(super.trigger, {super.control, super.alt, super.shift})
    : super(includeRepeats: false);
}

bool get editingText =>
    primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() !=
    null;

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

Widget buttonFocus(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) => FocusOutline(
  focused: states.contains(WidgetState.focused),
  radius: 100,
  child: child!,
);

Widget focusAround(Widget child) {
  if (!isLinuxDesktop) return child;
  return Focus(
    canRequestFocus: false,
    child: Builder(
      builder: (context) =>
          FocusOutline(focused: Focus.of(context).hasFocus, child: child),
    ),
  );
}

/// [Tooltip] can't appear without animation.
Widget desktopTooltip(String label, {String? keys, required Widget child}) {
  if (!isLinuxDesktop) return child;
  final message = keys == null ? label : '$label ($keys)';
  return RawTooltip(
    semanticsTooltip: message,
    hoverDelay: const Duration(milliseconds: 500),
    animationStyle: AnimationStyle.noAnimation,
    ignorePointer: true,
    positionDelegate: (details) => positionDependentBox(
      size: details.overlaySize,
      childSize: details.tooltipSize,
      target: details.target,
      verticalOffset: details.targetSize.height / 2 + 5,
      preferBelow: true,
    ),
    tooltipBuilder: (context, _) {
      final theme = Theme.of(context);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.onSurface,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          message,
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.surface,
          ),
        ),
      );
    },
    child: child,
  );
}

Widget segmentLabel(String label, {String? keys}) {
  final text = Text(label, textAlign: TextAlign.center);
  if (!isLinuxDesktop) return text;
  final child = Builder(
    builder: (context) => FocusOutline(
      focused: Focus.of(context).hasFocus,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: text,
      ),
    ),
  );
  return keys == null ? child : desktopTooltip(label, keys: keys, child: child);
}
