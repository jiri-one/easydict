import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/speech.dart';
import '../data/speech_text.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import 'keyboard.dart';

Future<void> speakWord(
  BuildContext context,
  String text,
  Language language,
) async {
  final spoken = speechText(text, language);
  if (spoken.isEmpty) return;
  try {
    await speak(spoken, language);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).speechError)),
        snackBarAnimationStyle: isLinuxDesktop
            ? AnimationStyle.noAnimation
            : null,
      );
  }
}

class SpeechButton extends StatelessWidget {
  const SpeechButton({
    super.key,
    required this.text,
    required this.language,
    required this.keys,
  });
  final String text;
  final Language language;
  final String keys;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return desktopTooltip(
      l10n.speak,
      keys: keys,
      child: IconButton(
        tooltip: isLinuxDesktop ? null : l10n.speak,
        icon: const Icon(Icons.volume_up_outlined),
        onPressed: () => speakWord(context, text, language),
      ),
    );
  }
}
