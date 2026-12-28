import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import '../translation_controller.dart';

class ModelControl extends StatelessWidget {
  const ModelControl({super.key, required this.controller, required this.from});

  final TranslationController controller;
  final Language from;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final direction = from == Language.eng
        ? '${l10n.english} → ${l10n.czech}'
        : '${l10n.czech} → ${l10n.english}';
    final engine = controller.engine;
    final download = controller.downloads[from];
    final Widget status;
    final Widget button;
    if (engine.isInstalled(from)) {
      status = Text(l10n.onDisk((engine.installedSize(from) / 1000000).ceil()));
      button = OutlinedButton(
        onPressed: controller.translating
            ? null
            : () => controller.delete(from),
        child: Text(l10n.delete),
      );
    } else if (download != null && !download.failed) {
      status = ValueListenableBuilder(
        valueListenable: download.percent,
        builder: (context, percent, _) => Text(l10n.downloading(percent)),
      );
      button = OutlinedButton(
        onPressed: download.cancellation.cancel,
        child: Text(l10n.cancel),
      );
    } else {
      status = Text(
        download == null
            ? '${(engine.downloadSize(from) / 1000000).ceil()} MB'
            : l10n.downloadError,
      );
      final label = Text(download == null ? l10n.download : l10n.retry);
      void start() => controller.download(from);
      final colors = Theme.of(context).colorScheme;
      // Changing the button type on download would discard keyboard focus.
      button = isLinuxDesktop
          ? OutlinedButton(
              onPressed: start,
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                overlayColor: Colors.transparent,
              ),
              child: label,
            )
          : FilledButton(onPressed: start, child: label);
    }
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(direction, style: Theme.of(context).textTheme.titleMedium),
            Semantics(liveRegion: true, child: status),
          ],
        ),
        button,
      ],
    );
  }
}
