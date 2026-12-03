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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final outline = theme.colorScheme.outline;
    final buttonStyle =
        IconButton.styleFrom(
          minimumSize: const Size.square(36),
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
    Widget button(IconData icon, String label, VoidCallback action) =>
        IconButton(
          icon: Icon(icon, size: 18),
          tooltip: label,
          onPressed: action,
          style: buttonStyle,
        );

    return CallbackShortcuts(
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
                : Border.all(color: outline),
          ),
          child: Overlay.wrap(
            child: Column(
              children: [
                Material(
                  color: theme.colorScheme.surface,
                  shape: Border(bottom: BorderSide(color: outline)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: DragToMoveArea(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                heightFactor: 1.2,
                                child: Text(
                                  l10n.appTitle,
                                  style: theme.textTheme.titleMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ),
                        button(
                          Icons.remove,
                          l10n.minimizeWindow,
                          windowManager.minimize,
                        ),
                        _maximized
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
                ),
                Expanded(child: widget.child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
