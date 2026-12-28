import 'package:material_ui/material_ui.dart';

import 'data/dictionary.dart';
import 'data/open_dictionary.dart';
import 'desktop_font.dart';
import 'l10n/app_localizations.dart';
import 'settings.dart';
import 'translation_controller.dart';
import 'ui/home_page.dart';
import 'ui/keyboard.dart';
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
  final focus = isLinuxDesktop ? buttonFocus : null;
  final overlay = isLinuxDesktop ? Colors.transparent : null;
  return ThemeData(
    fontFamily: fontFamily,
    colorScheme: colors,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    focusColor: overlay,
    iconButtonTheme: isLinuxDesktop
        ? const IconButtonThemeData(
            style: ButtonStyle(
              animationDuration: Duration.zero,
              backgroundBuilder: buttonFocus,
              overlayColor: WidgetStatePropertyAll(Colors.transparent),
            ),
          )
        : null,
    popupMenuTheme: isLinuxDesktop
        ? PopupMenuThemeData(
            elevation: 0,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: foreground, width: 2),
              borderRadius: BorderRadius.circular(6),
            ),
          )
        : null,
    tooltipTheme: isLinuxDesktop
        ? const TooltipThemeData(waitDuration: Duration(milliseconds: 500))
        : null,
    inputDecorationTheme: isLinuxDesktop
        ? InputDecorationThemeData(
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: foreground, width: 3),
            ),
            hintFadeDuration: Duration.zero,
          )
        : null,
    expansionTileTheme: const ExpansionTileThemeData(
      expansionAnimationStyle: AnimationStyle.noAnimation,
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        animationDuration: Duration.zero,
        overlayColor: overlay,
        foregroundColor: foreground,
        side: BorderSide(color: foreground),
      ).copyWith(backgroundBuilder: focus),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        animationDuration: Duration.zero,
        overlayColor: overlay,
        minimumSize: const Size(64, 48),
      ).copyWith(backgroundBuilder: focus),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        animationDuration: Duration.zero,
        overlayColor: overlay,
      ).copyWith(backgroundBuilder: focus),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        animationDuration: Duration.zero,
        foregroundColor: colors.onSurface,
        overlayColor: overlay,
        selectedForegroundColor: colors.onSecondary,
        selectedBackgroundColor: colors.secondary,
        padding: isLinuxDesktop ? EdgeInsets.zero : null,
      ),
    ),
  );
}

class EasyDictApp extends StatefulWidget {
  const EasyDictApp({
    super.key,
    required this.settings,
    this.initialQuery = '',
    this.initialTranslate = false,
    this.translation,
    this.desktopFont,
  });

  final Settings settings;
  final String initialQuery;
  final bool initialTranslate;
  final TranslationController? translation;
  final DesktopFont? desktopFont;

  @override
  State<EasyDictApp> createState() => _EasyDictAppState();
}

class _EasyDictAppState extends State<EasyDictApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  Future<Dictionary> _dictionary = openDictionary();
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
      home: FutureBuilder(future: _dictionary, builder: _home),
    ),
  );

  Widget _home(BuildContext context, AsyncSnapshot<Dictionary> snapshot) {
    if (snapshot.hasData) {
      return HomePage(
        dictionary: snapshot.data!,
        settings: widget.settings,
        initialQuery: widget.initialQuery,
        initialTranslate: widget.initialTranslate,
        translation: widget.translation,
      );
    }
    final l10n = AppLocalizations.of(context);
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
  }
}
