import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Cards that swipe sideways, each as tall as the tallest one.
///
/// The cards are first laid out offstage to find that height, so the deck
/// never cuts a card short at large text sizes. Offstage copies are not
/// painted, not read out by screen readers and cannot be tapped.
class Deck extends StatefulWidget {
  final PageController controller;
  final List<Widget> children;
  final ValueChanged<int>? onPage;
  const Deck({super.key, required this.controller, required this.children, this.onPage});

  static const gap = 6.0;

  @override
  State<Deck> createState() => _DeckState();
}

class _DeckState extends State<Deck> {
  final _heights = <int, double>{};

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth * widget.controller.viewportFraction - Deck.gap * 2;
      final tallest = _heights.values.fold(0.0, (a, b) => a > b ? a : b);
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Offstage(
          child: TickerMode(
            enabled: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, c) in widget.children.indexed)
                SizedBox(
                  width: w,
                  child: _Measure(onHeight: (h) {
                    if (mounted && _heights[i] != h) setState(() => _heights[i] = h);
                  }, child: c),
                ),
            ]),
          ),
        ),
        SizedBox(
          height: tallest == 0 ? 380 : tallest,
          child: PageView(
            controller: widget.controller,
            onPageChanged: widget.onPage,
            children: [for (final c in widget.children) Padding(padding: const EdgeInsets.symmetric(horizontal: Deck.gap), child: c)],
          ),
        ),
      ]);
    },
  );
}

/// Reports its child's height after each layout.
class _Measure extends SingleChildRenderObjectWidget {
  final ValueChanged<double> onHeight;
  const _Measure({required this.onHeight, required super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasure(onHeight);
  @override
  void updateRenderObject(BuildContext context, _RenderMeasure r) => r.onHeight = onHeight;
}

class _RenderMeasure extends RenderProxyBox {
  ValueChanged<double> onHeight;
  double? _last;
  _RenderMeasure(this.onHeight);
  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h == _last) return;
    _last = h;
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(h));
  }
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
    decoration: BoxDecoration(
      gradient: gradient,
      border: gradient == null ? Border.all(color: ring ?? Colors.transparent, width: 2.5) : null,
      borderRadius: BorderRadius.circular(size * 0.4),
    ),
    child: Container(
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(color: context.c.bg, borderRadius: BorderRadius.circular(size * 0.36)),
      child: Avatar(p, size: size),
    ),
  );
}

/// Bell that breathes and glows red while something is waiting.
class BellButton extends StatefulWidget {
  final int count;
  final VoidCallback onTap;
  const BellButton({super.key, required this.count, required this.onTap});
  @override
  State<BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<BellButton> with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  static const red = Color(0xFFE5321B);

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
    final calm = MediaQuery.disableAnimationsOf(context);
    if (widget.count > 0 && !calm) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath.stop();
      _breath.value = 0;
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
      child: Semantics(
        button: true,
        label: on ? 'Notifications, ${widget.count} new' : 'Notifications',
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: _breath,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_breath.value);
            return Transform.scale(
              scale: 1 + 0.1 * t,
              child: GestureDetector(
                onTap: widget.onTap,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: on ? Color.lerp(red.withValues(alpha: 0.14), red.withValues(alpha: 0.26), t) : c.surface,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: on
                        ? [
                            BoxShadow(
                              color: red.withValues(alpha: 0.18 + 0.3 * t),
                              blurRadius: 6 + 14 * t,
                              spreadRadius: 1 * t,
                            ),
                          ]
                        : null,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Center(child: Icon(on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 22, color: on ? red : c.ink)),
                      if (on)
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            height: 20,
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: red,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.bg, width: 2),
                            ),
                            child: Fixed(child: Text('${widget.count}', style: T.label(Colors.white, size: 11))),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
