import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Cards that swipe sideways, each as tall as the tallest one.
///
/// An invisible copy of the cards sets that height in the same layout pass,
/// so the deck never cuts a card short at large text sizes. The copy is not
/// painted, not read out by screen readers and cannot be tapped.
class Deck extends StatefulWidget {
  final PageController controller;
  final List<Widget> children;
  final ValueChanged<int>? onPage;
  /// Side margin of each card; zero when the deck already sits inside page padding.
  final double inset;
  const Deck({super.key, required this.controller, required this.children, this.onPage, this.inset = gap});

  /// Each card keeps the page's 20 dp margins and fills the width, so no
  /// neighbour peeks in from the sides.
  static const gap = 20.0;
  static double fraction(double width) => 1.0;

  /// A starting page far from zero, so the deck can be swiped both ways.
  static const start = 3000;

  @override
  State<Deck> createState() => _DeckState();
}

class _DeckState extends State<Deck> {
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth * widget.controller.viewportFraction - widget.inset * 2;
      if (w <= 0) return const SizedBox.shrink();
      // An invisible copy of every card sets the height in the same layout
      // pass, so the deck is always as tall as its tallest card, with no
      // one-frame jump when text, size or content changes.
      return Stack(
        children: [
          _Ghost(
            child: TickerMode(
              enabled: false,
              child: SizedBox(
                width: box.maxWidth,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [for (final c in widget.children) SizedBox(width: w, child: c)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: PageView.builder(
              controller: widget.controller,
              onPageChanged: (i) => widget.onPage?.call(i % widget.children.length),
              itemBuilder: (_, i) => Padding(
                padding: EdgeInsets.symmetric(horizontal: widget.inset),
                child: widget.children[i % widget.children.length],
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Takes up its child's size but is never painted, tapped or read out,
/// and, like Offstage, is skipped by anything that looks for visible widgets.
class _Ghost extends SingleChildRenderObjectWidget {
  const _Ghost({required Widget child}) : super(child: child);
  @override
  SingleChildRenderObjectElement createElement() => _GhostElement(this);
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGhost();
}

class _GhostElement extends SingleChildRenderObjectElement {
  _GhostElement(super.widget);
  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {}
}

class _RenderGhost extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {}
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}
}

class Dots extends StatelessWidget {
  final int count, at;
  const Dots({super.key, required this.count, required this.at});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == at ? 22 : 7,
            height: 7,
            decoration: BoxDecoration(color: i == at ? context.c.good : context.c.ink.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(4)),
          ),
      ],
    ),
  );
}

/// An avatar with a coloured ring that says where the person is.
class Ringed extends StatelessWidget {
  final Person p;
  final Color? ring;
  final double size;
  final Gradient? gradient;
  const Ringed(this.p, {super.key, this.ring, this.size = 44, this.gradient});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2.5),
    decoration: sq(
      gradient: gradient,
      border: gradient == null ? Border.all(color: ring ?? context.c.line, width: 2.5) : null,
      borderRadius: BorderRadius.circular(size * 0.4),
    ),
    child: Container(
      padding: const EdgeInsets.all(1.5),
      decoration: sq(color: context.c.bg, borderRadius: BorderRadius.circular(size * 0.36)),
      child: Avatar(p, size: size),
    ),
  );
}

/// Bell with a small dot that breathes slowly while something is unread.
class BellButton extends StatefulWidget {
  final int count;
  final VoidCallback onTap;
  const BellButton({super.key, required this.count, required this.onTap});
  @override
  State<BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<BellButton> with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BellButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.count > 0 && !MediaQuery.disableAnimationsOf(context)) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath.stop();
      _breath.value = 1;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final on = widget.count > 0;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: IconButton(
        tooltip: on ? 'Notifications, ${widget.count} new' : 'Notifications',
        onPressed: widget.onTap,
        style: IconButton.styleFrom(
          backgroundColor: c.control,
          elevation: c.isLight ? 3 : 0,
          shadowColor: const Color(0x8822601F),
          fixedSize: const Size(48, 48),
          shape: const CircleBorder(),
        ),
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(Icons.notifications_none_rounded, size: 22, color: c.ink),
            if (on)
              Positioned(
                right: -7,
                top: -6,
                child: FadeTransition(
                  opacity: Tween(begin: 0.7, end: 1.0).animate(CurvedAnimation(parent: _breath, curve: Curves.easeInOut)),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 17),
                    height: 17,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.good,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: c.control, width: 1.5),
                    ),
                    child: Text(widget.count > 9 ? '9+' : '${widget.count}', style: T.label(c.isLight ? Colors.white : const Color(0xFF0B140C), size: 9.5)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
