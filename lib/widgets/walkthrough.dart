import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// One page of a walkthrough.
class WalkStep {
  final String title, blurb;
  final WidgetBuilder body;
  final bool Function() valid;
  final String next;
  const WalkStep(this.title, this.blurb, this.body, {required this.valid, this.next = 'Next'});
}

/// Steps through [steps] with a dotted-curve step navigator; Next stays above the keyboard.
class Walkthrough extends StatefulWidget {
  final List<WalkStep> steps;
  final Listenable listen;
  final Future<void> Function() onDone;
  final ValueChanged<int>? onLeaveStep;
  final Future<bool> Function(int step)? onBeforeLeave;
  final VoidCallback? onSaveExit;
  const Walkthrough({super.key, required this.steps, required this.listen, required this.onDone, this.onLeaveStep, this.onBeforeLeave, this.onSaveExit});
  @override
  State<Walkthrough> createState() => _WalkthroughState();
}

class _WalkthroughState extends State<Walkthrough> {
  int i = 0;
  int maxReached = 0;
  bool tried = false, busy = false;
  bool _leaving = false; // one navigation at a time: double taps stacked dialogs
  int attempt = 0;
  final _errScroll = _ErrorScroll();
  final _curveScroll = ScrollController();

  @override
  void dispose() {
    _curveScroll.dispose();
    super.dispose();
  }

  /// Highest step index unlocked by clearing all prior steps.
  int get _unlocked {
    var reach = 0;
    while (reach < widget.steps.length - 1 && widget.steps[reach].valid()) {
      reach++;
    }
    return reach > maxReached ? reach : maxReached;
  }

  void _scrollCurveTo(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_curveScroll.hasClients) return;
      final view = _curveScroll.position.viewportDimension;
      final target = (_DottedCurveNav.sidePad + index * _DottedCurveNav.stepWidth + _DottedCurveNav.stepWidth / 2 - view / 2).clamp(
        0.0,
        _curveScroll.position.maxScrollExtent,
      );
      _curveScroll.animateTo(target, duration: M.base, curve: Curves.easeOutCubic);
    });
  }

  Future<void> _next() async {
    if (_leaving) return;
    _leaving = true;
    try {
      await _nextInner();
    } finally {
      _leaving = false;
    }
  }

  Future<void> _nextInner() async {
    if (widget.onBeforeLeave != null && !await widget.onBeforeLeave!(i)) return;
    widget.onLeaveStep?.call(i);
    final step = widget.steps[i];
    if (!step.valid()) {
      HapticFeedback.mediumImpact();
      return setState(() {
        tried = true;
        attempt++;
      });
    }
    if (i < widget.steps.length - 1) {
      setState(() {
        i++;
        if (i > maxReached) maxReached = i;
        tried = false;
      });
      _scrollCurveTo(i);
      return;
    }
    setState(() => busy = true);
    try {
      await widget.onDone();
    } finally {
      // Always release, or one failed launch leaves the button dead (looked frozen).
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _back() async {
    if (_leaving) return;
    _leaving = true;
    try {
      await _backInner();
    } finally {
      _leaving = false;
    }
  }

  Future<void> _backInner() async {
    if (i == 0) {
      Navigator.pop(context);
      return;
    }
    if (widget.onBeforeLeave != null && !await widget.onBeforeLeave!(i)) return;
    widget.onLeaveStep?.call(i);
    setState(() {
      i--;
      tried = false;
    });
    _scrollCurveTo(i);
  }

  Future<void> _jumpTo(int target) async {
    if (target == i) return;
    if (widget.onBeforeLeave != null && !await widget.onBeforeLeave!(i)) return;
    widget.onLeaveStep?.call(i);
    if (target > i) {
      // Ensure every step before target is currently valid before jumping ahead.
      for (var k = i; k < target; k++) {
        if (!widget.steps[k].valid()) {
          setState(() {
            i = k;
            tried = true;
            attempt++;
          });
          _scrollCurveTo(i);
          return;
        }
      }
    }
    HapticFeedback.selectionClick();
    setState(() {
      i = target;
      if (i > maxReached) maxReached = i;
      tried = false;
    });
    _scrollCurveTo(i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final step = widget.steps[i];
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (popped, _) => popped ? null : _back(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: _back),
          title: Text('Step ${i + 1} of ${widget.steps.length}', style: T.label(c.muted, size: 12)),
          actions: [
            if (widget.onSaveExit != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton(
                  onPressed: () {
                    widget.onLeaveStep?.call(i);
                    widget.onSaveExit!();
                  },
                  child: Text('Save draft & exit', style: T.title(c.good, size: 13)),
                ),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: widget.listen,
            builder: (context, _) {
              final unlocked = _unlocked;
              return LayoutBuilder(
                builder: (context, box) {
                  // Short screens (landscape, keyboard up): the step curve scrolls with the content.
                  final compact = box.maxHeight < 420;
                  // Very short (landscape + keyboard): the Next button scrolls too, so nothing overflows.
                  final tiny = box.maxHeight < 200;
                  final nav = _DottedCurveNav(steps: widget.steps, current: i, unlocked: unlocked, controller: _curveScroll, onTap: _jumpTo);
                  final button = Container(
                    decoration: BoxDecoration(
                      color: c.bg,
                      border: Border(top: BorderSide(color: c.line)),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                    child: Row(
                      children: [
                        if (i > 0) ...[
                          AppButton('Back', icon: Icons.arrow_back_rounded, kind: Btn.outline, onTap: busy ? () {} : _back),
                          const SizedBox(width: 10),
                        ],
                        Expanded(child: AppButton(busy ? 'Please wait…' : step.next, expand: true, onTap: busy ? () {} : _next)),
                      ],
                    ),
                  );
                  return Column(
                    children: [
                      if (!compact) nav,
                      Expanded(
                        // The step sits in the middle of the space left; it re-centres as the keyboard opens.
                        child: LayoutBuilder(
                          builder: (context, area) => SingleChildScrollView(
                            key: ValueKey(i),
                            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.fromLTRB(20, compact ? 0 : 14, 20, 20),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: (area.maxHeight - (compact ? 0 : 14) - 20).clamp(0, double.infinity)),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (compact) Padding(padding: const EdgeInsets.only(bottom: 10), child: nav),
                                  Text(step.title, style: T.h1(c.ink)),
                                  const SizedBox(height: 6),
                                  Text(step.blurb, style: T.body(c.muted)),
                                  const SizedBox(height: 20),
                                  _Tried(tried, attempt, _errScroll, _jumpTo, child: Builder(builder: step.body)),
                                  if (tiny) Padding(padding: const EdgeInsets.only(top: 16), child: button),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!tiny) button,
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Horizontal scrollable dotted-curve step bar. Cleared steps and all prior levels are tappable.
/// The same winding step map, for forms that are not a [Walkthrough].
/// Steps before [reached] count as done.
class StepCurve extends StatefulWidget {
  final List<String> labels;
  final int current, reached;
  final ValueChanged<int> onTap;
  const StepCurve({super.key, required this.labels, required this.current, required this.reached, required this.onTap});
  @override
  State<StepCurve> createState() => _StepCurveState();
}

class _StepCurveState extends State<StepCurve> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(StepCurve old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current && _scroll.hasClients) {
      final w = _DottedCurveNav.stepWidth;
      final to = (_DottedCurveNav.sidePad + widget.current * w - (_scroll.position.viewportDimension - w) / 2).clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.animateTo(to, duration: M.base, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _DottedCurveNav(
    steps: [for (final (k, l) in widget.labels.indexed) WalkStep(l, '', (_) => const SizedBox(), valid: () => k < widget.reached || k < widget.current)],
    current: widget.current,
    unlocked: widget.reached,
    controller: _scroll,
    onTap: widget.onTap,
  );
}

class _DottedCurveNav extends StatelessWidget {
  final List<WalkStep> steps;
  final int current, unlocked;
  final ScrollController controller;
  final ValueChanged<int> onTap;
  const _DottedCurveNav({required this.steps, required this.current, required this.unlocked, required this.controller, required this.onTap});

  static const double stepWidth = 84;
  static const double sidePad = 14;
  static const double height = 74;
  static const double _highY = 18;
  static const double _lowY = 30;

  static double _nodeY(int idx) => idx.isEven ? _highY : _lowY;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final totalW = sidePad * 2 + steps.length * stepWidth;
    final cleared = [for (final s in steps) s.valid()];
    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: totalW,
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _CurvePainter(count: steps.length, unlocked: unlocked, cleared: cleared, activeColor: c.good, idleColor: c.outline),
                ),
              ),
              for (var k = 0; k < steps.length; k++)
                Positioned(
                  left: sidePad + k * stepWidth,
                  top: 0,
                  width: stepWidth,
                  height: height,
                  child: _StepNode(
                    index: k,
                    title: steps[k].title,
                    yCenter: _nodeY(k),
                    isCurrent: k == current,
                    isCleared: k <= unlocked && cleared[k] && k != current,
                    isUnlocked: k <= unlocked,
                    onTap: k <= unlocked ? () => onTap(k) : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepNode extends StatelessWidget {
  final int index;
  final String title;
  final double yCenter;
  final bool isCurrent, isCleared, isUnlocked;
  final VoidCallback? onTap;
  const _StepNode({
    required this.index,
    required this.title,
    required this.yCenter,
    required this.isCurrent,
    required this.isCleared,
    required this.isUnlocked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final size = isCurrent ? 30.0 : 24.0;
    return Semantics(
      button: onTap != null,
      selected: isCurrent,
      enabled: isUnlocked,
      label: 'Step ${index + 1}: $title',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: yCenter - size / 2,
              child: AnimatedContainer(
                duration: M.quick,
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isCurrent ? limeGradient : null,
                  color: isCurrent
                      ? null
                      : isCleared
                      ? c.good
                      : isUnlocked
                      ? c.card
                      : c.surface,
                  border: Border.all(
                    color: isCurrent
                        ? c.ink
                        : isCleared
                        ? c.good
                        : isUnlocked
                        ? c.good
                        : c.outline,
                    width: isCurrent ? 2 : 1.5,
                  ),
                  boxShadow: isCurrent ? c.lift : null,
                ),
                child: isCleared
                    ? Icon(Icons.check_rounded, size: 14, color: c.isLight ? Colors.white : G.abyss)
                    : Text(
                        '${index + 1}',
                        style: T.label(
                          isCurrent
                              ? onLime
                              : isUnlocked
                              ? c.ink
                              : c.muted,
                          size: 11,
                        ),
                      ),
              ),
            ),
            Positioned(
              left: 4,
              right: 4,
              bottom: 6,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: T.label(
                  isCurrent
                      ? c.ink
                      : isUnlocked
                      ? c.muted
                      : c.muted.withValues(alpha: 0.55),
                  size: 10.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  final int count, unlocked;
  final List<bool> cleared;
  final Color activeColor, idleColor;
  const _CurvePainter({required this.count, required this.unlocked, required this.cleared, required this.activeColor, required this.idleColor});

  @override
  void paint(Canvas canvas, Size size) {
    for (var k = 0; k < count - 1; k++) {
      final x0 = _DottedCurveNav.sidePad + k * _DottedCurveNav.stepWidth + _DottedCurveNav.stepWidth / 2;
      final y0 = _DottedCurveNav._nodeY(k);
      final x1 = _DottedCurveNav.sidePad + (k + 1) * _DottedCurveNav.stepWidth + _DottedCurveNav.stepWidth / 2;
      final y1 = _DottedCurveNav._nodeY(k + 1);
      final path = Path()
        ..moveTo(x0, y0)
        ..cubicTo((x0 + x1) / 2, y0, (x0 + x1) / 2, y1, x1, y1);
      final active = k < unlocked && cleared[k];
      // Done: one solid line. Still to do: a dotted trail.
      if (active) {
        final line = Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round;
        for (final metric in path.computeMetrics()) {
          canvas.drawPath(metric.extractPath(14, metric.length - 14), line);
        }
        continue;
      }
      final dot = Paint()
        ..color = idleColor
        ..style = PaintingStyle.fill;
      for (final metric in path.computeMetrics()) {
        const step = 7.0;
        for (var d = 14.0; d < metric.length - 14.0; d += step) {
          final pos = metric.getTangentForOffset(d)?.position;
          if (pos != null) canvas.drawCircle(pos, 1.4, dot);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.count != count || old.unlocked != unlocked || old.activeColor != activeColor || old.idleColor != idleColor || !listEquals(old.cleared, cleared);
}

/// Lets step bodies know whether to show errors (after a blocked Next).
class _Tried extends InheritedWidget {
  final bool tried;
  final int attempt;
  final _ErrorScroll scroll;
  final Future<void> Function(int) jump;
  const _Tried(this.tried, this.attempt, this.scroll, this.jump, {required super.child});
  @override
  bool updateShouldNotify(_Tried old) => old.tried != tried || old.attempt != attempt;
}

class _ErrorScroll {
  int claimed = -1;
}

bool walkTried(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Tried>()?.tried ?? false;

/// Jumps the enclosing walkthrough to step [index] (e.g. review-page "Edit" links).
void walkJump(BuildContext context, int index) => context.getInheritedWidgetOfExactType<_Tried>()?.jump(index);

/// Call from an error widget: the first one shown after a blocked Next scrolls into view.
void walkRevealError(BuildContext context) {
  final t = context.dependOnInheritedWidgetOfExactType<_Tried>();
  if (t == null || !t.tried || t.scroll.claimed == t.attempt) return;
  t.scroll.claimed = t.attempt;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) Scrollable.ensureVisible(context, duration: M.base, curve: Curves.easeOutCubic, alignment: 0.2);
  });
}
