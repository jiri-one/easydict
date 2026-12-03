import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../l10n/app_localizations.dart';

bool get isLinuxDesktop =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

class LinuxWindowFrame extends StatefulWidget {
  const LinuxWindowFrame({super.key, required this.child});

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

  @override
  Widget build(BuildContext context) => _WindowState(
    maximized: _maximized,
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyQ, control: true):
            windowManager.close,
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

PreferredSizeWidget pageHeader(String title) {
  if (!isLinuxDesktop) return AppBar(title: Text(title));
  return LinuxHeaderBar(leading: const BackButton(), title: title);
}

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

class LinuxHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const LinuxHeaderBar({
    super.key,
    this.leading,
    this.title,
    this.content,
    this.actions = const [],
  });

  static const height = 52.0;
  final Widget? leading;
  final String? title;
  final Widget? content;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final outline = theme.colorScheme.outline;
    final compact = MediaQuery.sizeOf(context).width < 320;
    final maximized =
        context.dependOnInheritedWidgetOfExactType<_WindowState>()?.maximized ??
        false;
    final buttonStyle = linuxHeaderButtonStyle(
      context,
      width: compact ? 30 : 36,
    );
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
      child: SizedBox(
        height: height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned.fill(
              child: DragToMoveArea(child: SizedBox.expand()),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 8),
              child: Row(
                children: [
                  ?leading,
                  Expanded(
                    child:
                        content ??
                        DragToMoveArea(
                          child: Text(
                            title ?? l10n.appTitle,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                  ),
                  ...actions,
                  if (actions.isNotEmpty) SizedBox(width: compact ? 6 : 12),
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
                  button(Icons.close, l10n.closeWindow, windowManager.close),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
