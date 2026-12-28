import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import 'keyboard.dart';
import 'mode_picker.dart';

class LinuxWindowFrame extends StatefulWidget {
  const LinuxWindowFrame({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<LinuxWindowFrame> createState() => _LinuxWindowFrameState();
}

class _LinuxWindowFrameState extends State<LinuxWindowFrame>
    with WindowListener {
  bool _maximized = false;
  bool _fullscreen = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    FocusManager.instance.addEarlyKeyEventHandler(_keyEvent);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_keyEvent);
    windowManager.removeListener(this);
    super.dispose();
  }

  KeyEventResult _keyEvent(KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyDownEvent && key == LogicalKeyboardKey.escape) {
      // RawTooltip would consume the first Escape.
      Tooltip.dismissAllToolTips();
    }
    final once =
        key == LogicalKeyboardKey.escape ||
        !editingText &&
            {
              LogicalKeyboardKey.enter,
              LogicalKeyboardKey.numpadEnter,
              LogicalKeyboardKey.space,
            }.contains(key);
    return event is KeyRepeatEvent && once
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  @override
  void onWindowEnterFullScreen() => setState(() => _fullscreen = true);

  @override
  void onWindowLeaveFullScreen() => setState(() => _fullscreen = false);

  void _back({bool closeWindow = false}) {
    final navigator = widget.navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.maybePop();
    } else if (closeWindow) {
      windowManager.close();
    }
  }

  @override
  Widget build(BuildContext context) => _WindowState(
    maximized: _maximized,
    child: CallbackShortcuts(
      bindings: {
        const PressOnce(LogicalKeyboardKey.keyQ, control: true):
            windowManager.close,
        const PressOnce(LogicalKeyboardKey.keyW, control: true): () =>
            _back(closeWindow: true),
        const PressOnce(LogicalKeyboardKey.arrowLeft, alt: true): _back,
        const SingleActivator(LogicalKeyboardKey.escape): _back,
      },
      child: DragToResizeArea(
        resizeEdgeSize: 4,
        enableResizeEdges: _maximized || _fullscreen ? const [] : null,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: _maximized || _fullscreen
                ? null
                : Border.all(color: Theme.of(context).colorScheme.outline),
          ),
          child: widget.child,
        ),
      ),
    ),
  );
}

class _WindowState extends InheritedWidget {
  const _WindowState({required this.maximized, required super.child});

  final bool maximized;

  @override
  bool updateShouldNotify(_WindowState oldWidget) =>
      maximized != oldWidget.maximized;
}

PreferredSizeWidget pageHeader(
  BuildContext context, [
  String? title,
  FocusNode? back,
]) {
  if (!isLinuxDesktop) return AppBar(title: Text(title!));
  return PreferredSize(
    preferredSize: Size.fromHeight(_headerHeight(context)),
    child: LinuxHeaderBar(
      leading: title == null
          ? null
          : desktopTooltip(
              MaterialLocalizations.of(context).backButtonTooltip,
              keys: 'Esc / Alt+← / Ctrl+W',
              child: IconButton(
                autofocus: back != null,
                focusNode: back,
                onPressed: () => Navigator.maybePop(context),
                icon: const BackButtonIcon(),
                style: linuxHeaderButtonStyle(context),
              ),
            ),
      title: title,
    ),
  );
}

double _headerHeight(BuildContext context) =>
    max(52, MediaQuery.textScalerOf(context).scale(30) + 16);

double headerIconSize(BuildContext context, double size) => min(
  MediaQuery.textScalerOf(context).scale(size),
  MediaQuery.sizeOf(context).width < 320 ? 26 : _headerHeight(context) - 12,
);

ButtonStyle linuxHeaderButtonStyle(BuildContext context) =>
    IconButton.styleFrom(
      iconSize: headerIconSize(context, 24),
      overlayColor: Colors.transparent,
      minimumSize: const Size.square(36),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ).copyWith(backgroundBuilder: _rectangularFocus);

Widget _rectangularFocus(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) => FocusOutline(focused: states.contains(WidgetState.focused), child: child!);

class LinuxHeaderBar extends StatelessWidget {
  const LinuxHeaderBar({
    super.key,
    this.leading,
    this.title,
    this.picker,
    this.language,
    this.menu,
    this.translator = false,
    this.onSwitch,
  });

  final Widget? leading;
  final String? title;
  final ModePicker<Object?>? picker;
  final Widget? language;
  final Widget? menu;
  final bool translator;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: Border(bottom: BorderSide(color: colors.outline)),
      child: Stack(
        children: [
          const Positioned.fill(
            child: DragToMoveArea(child: SizedBox.expand()),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width < 320 ? 4 : 8,
            ),
            child: LayoutBuilder(builder: _layout),
          ),
        ],
      ),
    );
  }

  Widget _layout(BuildContext context, BoxConstraints box) {
    final compact = MediaQuery.sizeOf(context).width < 320;
    final height = _headerHeight(context);
    final buttonWidth = compact
        ? 30.0
        : max(36.0, headerIconSize(context, 18) + 12);
    final buttons = _windowButtons(context, buttonWidth);
    final picker = this.picker;
    if (picker == null) {
      return SizedBox(
        height: height,
        child: Row(
          spacing: 8,
          children: [
            ?leading,
            Expanded(
              child: DragToMoveArea(
                child: Text(
                  title ?? AppLocalizations.of(context).appTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            buttons,
          ],
        ),
      );
    }

    final menuWidth = compact ? 32.0 : headerIconSize(context, 24) + 12;
    final flagWidth = language == null
        ? 0.0
        : min(
            compact ? 48.0 : height,
            headerIconSize(context, 16) * 2 + (compact ? 8 : 12),
          );
    final gap = compact ? 4.0 : 12.0;
    final dragWidth = compact ? 16.0 : 24.0;
    final room = box.maxWidth - 3 * buttonWidth - menuWidth - gap - dragWidth;
    final tabs = onSwitch == null
        ? null
        : _Tabs(translator: translator, onSwitch: onSwitch!);
    final (dictionary, translation) = _Tabs.widths(context);
    final tabWidth = tabs == null ? 0.0 : dictionary + translation;
    final tabsBelow = tabWidth > room;
    final available = room - (tabsBelow ? 0 : tabWidth) - flagWidth;
    final widths = picker.widths(context);
    final optionsBelow = available < widths.collapsed;
    final options = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: available >= widths.expanded
                  ? widths.expanded
                  : widths.collapsed,
            ),
            child: picker,
          ),
        ),
        if (language != null)
          SizedBox(
            width: flagWidth,
            height: min(height - 8, flagWidth),
            child: language,
          ),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: Row(
            children: [
              if (!tabsBelow && tabs != null)
                SizedBox(width: tabWidth, child: tabs),
              const Spacer(),
              if (!optionsBelow) options,
              SizedBox(width: menuWidth, height: height - 8, child: menu),
              SizedBox(width: gap),
              buttons,
            ],
          ),
        ),
        if (tabsBelow)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: tabs),
        if (optionsBelow)
          Align(alignment: AlignmentDirectional.centerEnd, child: options),
      ],
    );
  }

  Widget _windowButtons(BuildContext context, double width) {
    final l10n = AppLocalizations.of(context);
    final maximized =
        context.dependOnInheritedWidgetOfExactType<_WindowState>()?.maximized ??
        false;
    Widget button(
      IconData icon,
      String label,
      VoidCallback action, {
      String? keys,
    }) => SizedBox(
      width: width,
      height: _headerHeight(context) - 8,
      child: desktopTooltip(
        label,
        keys: keys,
        child: IconButton(
          icon: Icon(icon, size: headerIconSize(context, 18)),
          onPressed: action,
          style: linuxHeaderButtonStyle(context),
        ),
      ),
    );
    return ExcludeFocus(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.remove, l10n.minimizeWindow, windowManager.minimize),
          maximized
              ? button(
                  Icons.filter_none,
                  l10n.restoreWindow,
                  windowManager.unmaximize,
                )
              : button(
                  Icons.crop_square,
                  l10n.maximizeWindow,
                  windowManager.maximize,
                ),
          button(
            Icons.close,
            l10n.closeWindow,
            windowManager.close,
            keys: 'Ctrl+Q',
          ),
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.translator, required this.onSwitch});

  final bool translator;
  final VoidCallback onSwitch;

  static TextStyle _style(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium!
          .copyWith(fontWeight: FontWeight.bold, height: 1.1);

  static (double, double) widths(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    double width(String label) =>
        labelWidth(context, label, _style(context)) + 28;
    return (width(l10n.dictionary), width(l10n.translateText));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(7));
    final (dictionary, translation) = widths(context);
    final narrow =
        MediaQuery.sizeOf(context).width < dictionary + translation + 16;
    Widget tab(String label, double width, bool selected) => Expanded(
      flex: narrow ? 1 : width.toInt(),
      child: desktopTooltip(
        label,
        keys: 'Alt+T / Ctrl+Page Up / Ctrl+Page Down',
        child: Semantics(
          selected: selected,
          child: TextButton(
            onPressed: selected ? () {} : onSwitch,
            style:
                TextButton.styleFrom(
                  overlayColor: Colors.transparent,
                  backgroundColor: selected ? colors.onSurface : colors.surface,
                  foregroundColor: selected ? colors.surface : colors.onSurface,
                  minimumSize: Size(0, _headerHeight(context) - 12),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.standard,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  shape: const RoundedRectangleBorder(),
                  textStyle: _style(context),
                ).copyWith(
                  backgroundBuilder: (context, states, child) => Padding(
                    padding: const EdgeInsets.all(4),
                    child: _rectangularFocus(context, states, child),
                  ),
                ),
            child: Text(label, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: colors.outline, width: 2),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tab(l10n.dictionary, dictionary, !translator),
              tab(l10n.translateText, translation, translator),
            ],
          ),
        ),
      ),
    );
  }
}
