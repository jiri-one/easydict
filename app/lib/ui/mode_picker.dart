import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../desktop_font.dart';
import 'desktop_menu.dart';
import 'keyboard.dart';

double labelWidth(BuildContext context, String label, TextStyle style) =>
    TextPainter.computeWidth(
      text: TextSpan(text: label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    ).ceilToDouble();

class ModePicker<T> extends StatelessWidget {
  const ModePicker({
    super.key,
    required this.mode,
    required this.labels,
    required this.title,
    required this.onChanged,
  });

  final T mode;
  final Map<T, String> labels;
  final String title;
  final ValueChanged<T> onChanged;

  ({double expanded, double collapsed}) widths(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    double longest(TextStyle style) => labels.values
        .map((label) => labelWidth(context, label, style))
        .reduce(max);
    return (
      expanded: (longest(theme.labelLarge!) + 20) * labels.length,
      collapsed:
          longest(theme.bodyMedium!) +
          min(MediaQuery.textScalerOf(context).scale(18), 28) +
          12,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      if (isLinuxDesktop) {
        if (box.maxWidth < widths(context).expanded) {
          return desktopMenu<T>(
            tooltip: withKeys(
              '$title: ${labels[mode]}',
              'Alt+1 / Alt+2 / Alt+3',
            ),
            onSelected: onChanged,
            items: [
              for (final (index, entry) in labels.entries.indexed)
                DesktopMenuItem(
                  value: entry.key,
                  label: entry.value,
                  keys: 'Alt+${index + 1}',
                  autofocus: mode == entry.key,
                  checked: mode == entry.key,
                ),
            ],
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      labels[mode]!,
                      style: const TextStyle(height: 1.2),
                    ),
                  ),
                  Icon(Icons.arrow_drop_down, size: min(scaler.scale(18), 28)),
                ],
              ),
            ),
          );
        }
      } else if (box.maxWidth < scaler.scale(330)) {
        return _menu(context);
      }
      return SegmentedButton<T>(
        showSelectedIcon: false,
        style: isLinuxDesktop
            ? const ButtonStyle(
                padding: WidgetStatePropertyAll(EdgeInsets.zero),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null,
        segments: [
          for (final (index, entry) in labels.entries.indexed)
            ButtonSegment(
              value: entry.key,
              label: segmentLabel(entry.value, keys: 'Alt+${index + 1}'),
            ),
        ],
        selected: {mode},
        onSelectionChanged: (modes) => onChanged(modes.single),
      );
    },
  );

  Widget _menu(BuildContext context) {
    final theme = Theme.of(context);
    final highlight = theme.colorScheme.onSurface.withValues(alpha: 0.12);
    return Theme(
      data: theme.copyWith(hoverColor: highlight, focusColor: highlight),
      child: PopupMenuButton<T>(
        initialValue: mode,
        position: PopupMenuPosition.under,
        tooltip: '$title: ${labels[mode]}',
        popUpAnimationStyle: AnimationStyle.noAnimation,
        onSelected: onChanged,
        itemBuilder: (context) => [
          for (final entry in labels.entries)
            CheckedPopupMenuItem(
              checked: mode == entry.key,
              value: entry.key,
              child: Text(entry.value),
            ),
        ],
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outline),
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(labels[mode]!)),
              const Icon(Icons.arrow_drop_down, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
