import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../desktop_font.dart';
import '../l10n/app_localizations.dart';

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
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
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
        const SingleActivator(LogicalKeyboardKey.keyQ, control: true):
            windowManager.close,
        const SingleActivator(LogicalKeyboardKey.keyW, control: true): () =>
            _back(closeWindow: true),
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _back,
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

PreferredSizeWidget pageHeader(BuildContext context, [String? title]) {
  if (!isLinuxDesktop) return AppBar(title: Text(title!));
  return PreferredSize(
    preferredSize: Size.fromHeight(_headerHeight(context)),
    child: LinuxHeaderBar(
      leading: title != null ? const BackButton() : null,
      title: title,
    ),
  );
}

double _headerHeight(BuildContext context) =>
    max(52, MediaQuery.textScalerOf(context).scale(30) + 16);

ButtonStyle linuxHeaderButtonStyle(BuildContext context, {double width = 36}) {
  final outline = Theme.of(context).colorScheme.outline;
  return IconButton.styleFrom(
    minimumSize: Size(width, 36),
    padding: EdgeInsets.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  ).copyWith(
    side: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)
          ? BorderSide(color: outline)
          : BorderSide.none,
    ),
  );
}

class LinuxHeaderBar extends StatelessWidget {
  const LinuxHeaderBar({
    super.key,
    this.leading,
    this.title,
    this.content,
    this.minimumContentWidth = 0,
    this.actions = const [],
  });

  final Widget? leading;
  final String? title;
  final Widget? content;
  final double minimumContentWidth;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final outline = theme.colorScheme.outline;
    final compact = MediaQuery.sizeOf(context).width < 320;
    final padding = compact ? 4.0 : 8.0;
    final buttonWidth = compact ? 30.0 : 36.0;
    final gap = compact ? 6.0 : 12.0;
    final maximized =
        context.dependOnInheritedWidgetOfExactType<_WindowState>()?.maximized ??
        false;
    final buttonStyle = linuxHeaderButtonStyle(context, width: buttonWidth);
    Widget button(IconData icon, String label, VoidCallback action) =>
        IconButton(
          icon: Icon(icon, size: 18),
          tooltip: label,
          onPressed: action,
          style: buttonStyle,
        );

    return Material(
      color: theme.colorScheme.surface,
      shape: Border(bottom: BorderSide(color: outline)),
      child: LayoutBuilder(
        builder: (context, box) {
          final controlsWidth =
              2 * padding +
              3 * buttonWidth +
              (actions.isEmpty ? 0 : actions.length * buttonWidth + gap);
          final below =
              content != null &&
              box.maxWidth - controlsWidth < minimumContentWidth;
          return Stack(
            children: [
              const Positioned.fill(
                child: DragToMoveArea(child: SizedBox.expand()),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: _headerHeight(context),
                      ),
                      child: Row(
                        children: [
                          ?leading,
                          Expanded(
                            child: below
                                ? const SizedBox.shrink()
                                : content ??
                                      DragToMoveArea(
                                        child: Text(
                                          title ?? l10n.appTitle,
                                          style: theme.textTheme.titleMedium,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                          ),
                          for (final action in actions)
                            SizedBox(width: buttonWidth, child: action),
                          if (actions.isNotEmpty) SizedBox(width: gap),
                          button(
                            Icons.remove,
                            l10n.minimizeWindow,
                            windowManager.minimize,
                          ),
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
                          ),
                        ],
                      ),
                    ),
                    if (below) content!,
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
