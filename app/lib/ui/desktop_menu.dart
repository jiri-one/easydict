import 'package:material_ui/material_ui.dart';

import 'keyboard.dart';

Widget desktopMenu<T>({
  GlobalKey<PopupMenuButtonState<T>>? key,
  required String tooltip,
  String? keys,
  required Widget child,
  required List<DesktopMenuItem<T>> items,
  required ValueChanged<T> onSelected,
}) => PopupMenuButton<T>(
  key: key,
  tooltip: '',
  position: PopupMenuPosition.under,
  popUpAnimationStyle: AnimationStyle.noAnimation,
  constraints: const BoxConstraints(minWidth: 160, maxWidth: 460),
  itemBuilder: (_) => items,
  onSelected: onSelected,
  child: desktopTooltip(
    tooltip,
    keys: keys,
    child: Builder(
      builder: (context) =>
          FocusOutline(focused: Focus.of(context).hasFocus, child: child),
    ),
  ),
);

class DesktopMenuItem<T> extends PopupMenuEntry<T> {
  const DesktopMenuItem({
    super.key,
    required this.value,
    required this.label,
    this.keys,
    this.checked,
    this.autofocus = false,
  });

  final T value;
  final String label;
  final String? keys;
  final bool? checked;
  final bool autofocus;

  @override
  double get height => 48;

  @override
  bool represents(T? value) => this.value == value;

  @override
  State<DesktopMenuItem<T>> createState() => _DesktopMenuItemState<T>();
}

class _DesktopMenuItemState<T> extends State<DesktopMenuItem<T>> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final narrow =
        MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(184);
    WidgetStateProperty<Color> color(Color normal, Color focused) =>
        WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused) ? focused : normal,
        );
    return Semantics(
      checked: widget.checked,
      child: TextButton(
        autofocus: widget.autofocus,
        onPressed: () => Navigator.pop(context, widget.value),
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
          minimumSize: WidgetStatePropertyAll(Size(0, widget.height)),
          visualDensity: VisualDensity.standard,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          backgroundColor: color(colors.surface, colors.onSurface),
          foregroundColor: color(colors.onSurface, colors.surface),
          backgroundBuilder: (_, _, child) => child!,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
        child: Row(
          spacing: 12,
          children: [
            if (widget.checked case final checked?)
              Icon(checked ? Icons.check : null),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.label),
                  if (narrow && widget.keys != null)
                    Text(widget.keys!, textAlign: TextAlign.end),
                ],
              ),
            ),
            if (!narrow && widget.keys != null) Text(widget.keys!),
          ],
        ),
      ),
    );
  }
}
