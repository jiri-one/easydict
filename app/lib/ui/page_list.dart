import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../desktop_font.dart';
import 'linux_window_frame.dart';

Future<void> openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => page,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );

Map<ShortcutActivator, VoidCallback> scrollKeys(
  BuildContext context,
  ScrollController controller, {
  FocusNode? back,
}) {
  final line = MediaQuery.textScalerOf(context).scale(30);
  void move({double pixels = 0, double pages = 0, bool? end}) {
    if (!controller.hasClients) return;
    final position = controller.position;
    final page = position.viewportDimension * .85;
    final offset = switch (end) {
      true => position.maxScrollExtent,
      false => position.minScrollExtent,
      null => position.pixels + pixels.clamp(-page, page) + pages * page,
    };
    back?.requestFocus();
    position.moveTo(offset);
  }

  void arrow(TraversalDirection direction, double pixels) {
    if (back == null ||
        back.hasFocus && controller.offset > 0 ||
        !primaryFocus!.focusInDirection(direction)) {
      move(pixels: pixels);
    }
  }

  return {
    const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
        arrow(TraversalDirection.down, line),
    const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
        arrow(TraversalDirection.up, -line),
    const SingleActivator(LogicalKeyboardKey.pageDown): () => move(pages: 1),
    const SingleActivator(LogicalKeyboardKey.pageUp): () => move(pages: -1),
    if (back != null) ...{
      const SingleActivator(LogicalKeyboardKey.home): () => move(end: false),
      const SingleActivator(LogicalKeyboardKey.end): () => move(end: true),
    },
  };
}

class PageList extends StatefulWidget {
  const PageList({
    super.key,
    required this.title,
    required this.children,
    this.padding,
  });

  final String title;
  final List<Widget> children;
  final EdgeInsets? padding;

  @override
  State<PageList> createState() => _PageListState();
}

class _PageListState extends State<PageList> {
  final _back = FocusNode();
  final _scroll = ScrollController();
  late final _traversal = WidgetOrderTraversalPolicy(
    requestFocusCallback:
        (node, {alignment, alignmentPolicy, curve, duration}) {
          node.requestFocus();
          if (node == _back) return _scroll.jumpTo(0);
          // Tab can wrap, or target a control taller than the viewport.
          for (final edge in [
            ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          ]) {
            Scrollable.ensureVisible(node.context!, alignmentPolicy: edge);
          }
        },
  );

  @override
  void dispose() {
    _scroll.dispose();
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      appBar: pageHeader(context, widget.title, _back),
      body: SafeArea(
        child: isLinuxDesktop
            // Tab must reach controls outside the viewport.
            ? SingleChildScrollView(
                controller: _scroll,
                padding: widget.padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: widget.children,
                ),
              )
            : ListView(padding: widget.padding, children: widget.children),
      ),
    );
    return isLinuxDesktop
        ? CallbackShortcuts(
            bindings: scrollKeys(context, _scroll, back: _back),
            child: FocusTraversalGroup(policy: _traversal, child: page),
          )
        : page;
  }
}
