import 'package:material_ui/material_ui.dart';

import '../desktop_font.dart';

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

  static const _arrowSize = 18.0;

  double minimumWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: labels[mode],
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = (painter.minIntrinsicWidth + _arrowSize).ceilToDouble();
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final picker = box.maxWidth < MediaQuery.textScalerOf(context).scale(330)
          ? _menu(context)
          : SegmentedButton<T>(
              showSelectedIcon: false,
              style: isLinuxDesktop
                  ? const ButtonStyle(
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 8),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    )
                  : null,
              segments: [
                for (final entry in labels.entries)
                  ButtonSegment(
                    value: entry.key,
                    label: Text(entry.value, textAlign: TextAlign.center),
                  ),
              ],
              selected: {mode},
              onSelectionChanged: (modes) => onChanged(modes.single),
            );
      return isLinuxDesktop
          ? Align(alignment: AlignmentDirectional.centerStart, child: picker)
          : picker;
    },
  );

  Widget _menu(BuildContext context) {
    final theme = Theme.of(context);
    final highlight = theme.colorScheme.onSurface.withValues(alpha: 0.12);
    final header = isLinuxDesktop;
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
          constraints: BoxConstraints(minHeight: header ? 36 : 48),
          decoration: header
              ? null
              : BoxDecoration(
                  border: Border.all(color: theme.colorScheme.outline),
                  borderRadius: BorderRadius.circular(24),
                ),
          padding: EdgeInsets.symmetric(
            horizontal: header ? 0 : 16,
            vertical: 4,
          ),
          child: Row(
            mainAxisSize: header ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(labels[mode]!)),
              const Icon(Icons.arrow_drop_down, size: _arrowSize),
            ],
          ),
        ),
      ),
    );
  }
}
