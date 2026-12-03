import 'package:material_ui/material_ui.dart';

import 'data/dictionary.dart';
import 'data/open_dictionary.dart';
import 'desktop_font.dart';
import 'l10n/app_localizations.dart';
import 'settings.dart';
import 'ui/home_page.dart';
import 'ui/linux_window_frame.dart';
import 'ui/logo.dart';

/// The EasyDict blue of the logo.
const brandColor = Color(0xFF387FF2);

/// Not the generated [AppLocalizations.localizationsDelegates]: it lists the
/// Material localizations of flutter_localizations, which material_ui ignores.
const appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

ThemeData appTheme(Brightness brightness, {String? fontFamily}) {
  final foreground = brightness == Brightness.light
      ? Colors.black
      : Colors.white;
  final background = brightness == Brightness.light
      ? Colors.white
      : Colors.black;
  final colors =
      ColorScheme.fromSeed(
        seedColor: brandColor,
        brightness: brightness,
      ).copyWith(
        primary: foreground,
        onPrimary: background,
        secondary: foreground,
        onSecondary: background,
        secondaryContainer: background,
        onSecondaryContainer: foreground,
        surface: background,
        onSurface: foreground,
        onSurfaceVariant: foreground,
        outline: foreground,
        outlineVariant: foreground,
        surfaceContainerLowest: background,
        surfaceContainerLow: background,
        surfaceContainer: background,
        surfaceContainerHigh: background,
        surfaceContainerHighest: background,
        surfaceTint: Colors.transparent,
      );
  return ThemeData(
    fontFamily: fontFamily,
    colorScheme: colors,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    expansionTileTheme: const ExpansionTileThemeData(
      expansionAnimationStyle: AnimationStyle.noAnimation,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        animationDuration: Duration.zero,
        foregroundColor: foreground,
        side: BorderSide(color: foreground),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(animationDuration: Duration.zero),
    ),
    // Filled selection stays visible on monochrome displays.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        animationDuration: Duration.zero,
        foregroundColor: colors.onSurface,
        selectedForegroundColor: colors.onSecondary,
        selectedBackgroundColor: colors.secondary,
      ),
    ),
  );
}

class EasyDictApp extends StatefulWidget {
  const EasyDictApp({
    super.key,
    required this.settings,
    this.initialQuery = '',
    this.desktopFont,
  });

  final Settings settings;
  final String initialQuery;
  final DesktopFont? desktopFont;

  @override
  State<EasyDictApp> createState() => _EasyDictAppState();
}

class _EasyDictAppState extends State<EasyDictApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late DesktopFont? _font = widget.desktopFont;

  @override
  void initState() {
    super.initState();
    if (isLinuxDesktop) {
      desktopFontChannel.setMethodCallHandler((call) async {
        if (call.method != 'fontChanged') return;
        if (parseDesktopFont(call.arguments) case final font?
            when font != _font) {
          setState(() => _font = font);
        }
      });
    }
  }

  @override
  void dispose() {
    if (isLinuxDesktop) desktopFontChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.settings,
    builder: (context, _) => MaterialApp(
      navigatorKey: _navigatorKey,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: appTheme(Brightness.light, fontFamily: _font?.family),
      darkTheme: appTheme(Brightness.dark, fontFamily: _font?.family),
      themeMode: widget.settings.themeMode,
      themeAnimationDuration: Duration.zero,
      locale: widget.settings.locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: isLinuxDesktop
          ? (context, child) {
              final media = MediaQuery.of(context);
              final font = _font;
              return MediaQuery(
                data: font == null
                    ? media
                    : media.copyWith(
                        textScaler: desktopTextScaler(font, media.textScaler),
                      ),
                child: LinuxWindowFrame(
                  navigatorKey: _navigatorKey,
                  child: child!,
                ),
              );
            }
          : null,
      home: _DictionaryLoader(
        settings: widget.settings,
        initialQuery: widget.initialQuery,
      ),
    ),
  );
}

class _DictionaryLoader extends StatefulWidget {
  const _DictionaryLoader({required this.settings, required this.initialQuery});

  final Settings settings;
  final String initialQuery;

  @override
  State<_DictionaryLoader> createState() => _DictionaryLoaderState();
}

class _DictionaryLoaderState extends State<_DictionaryLoader> {
  // the web app may not reach the server
  late Future<Dictionary> _dictionary = openDictionary();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _dictionary,
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context);
      if (snapshot.hasData) {
        return HomePage(
          dictionary: snapshot.data!,
          settings: widget.settings,
          initialQuery: widget.initialQuery,
        );
      }
      return Scaffold(
        appBar: isLinuxDesktop ? pageHeader(context) : null,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Logo(size: 96),
                const SizedBox(height: 24),
                if (snapshot.hasError) ...[
                  Text(l10n.openError),
                  const SizedBox(height: 8),
                  SelectableText(
                    '${snapshot.error}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () =>
                        setState(() => _dictionary = openDictionary()),
                    child: Text(l10n.retry),
                  ),
                ] else
                  Text(l10n.loading),
              ],
            ),
          ),
        ),
      );
    },
  );
}
