import 'package:flutter/material.dart';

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

/// Steps through [steps] with a progress bar; Next stays blocked until the step is valid.
class Walkthrough extends StatefulWidget {
  final List<WalkStep> steps;
  final Listenable listen;
  final Future<void> Function() onDone;
  const Walkthrough({super.key, required this.steps, required this.listen, required this.onDone});
  @override
  State<Walkthrough> createState() => _WalkthroughState();
}

class _WalkthroughState extends State<Walkthrough> {
  int i = 0;
  bool tried = false, busy = false;

  Future<void> _next() async {
    final step = widget.steps[i];
    if (!step.valid()) return setState(() => tried = true);
    if (i < widget.steps.length - 1) return setState(() => (i++, tried = false));
    setState(() => busy = true);
    await widget.onDone();
    if (mounted) setState(() => busy = false);
  }

  void _back() => i == 0 ? Navigator.pop(context) : setState(() => (i--, tried = false));

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[i];
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (popped, _) => popped ? null : _back(),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: _back),
          title: Text('Step ${i + 1} of ${widget.steps.length}', style: T.label(context.c.muted)),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(value: (i + 1) / widget.steps.length, color: context.c.accent),
          ),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: widget.listen,
            builder: (context, _) => ListView(
              key: ValueKey(i),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Text(step.title, style: T.h1(context.c.ink)),
                const SizedBox(height: 6),
                Text(step.blurb, style: T.body(context.c.muted)),
                const SizedBox(height: 22),
                _Tried(tried, child: Builder(builder: step.body)),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: AppButton(busy ? 'Please wait…' : step.next, expand: true, onTap: busy ? () {} : _next),
          ),
        ),
      ),
    );
  }
}

/// Lets step bodies know whether to show errors (after a blocked Next).
class _Tried extends InheritedWidget {
  final bool tried;
  const _Tried(this.tried, {required super.child});
  @override
  bool updateShouldNotify(_Tried old) => old.tried != tried;
}

bool walkTried(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Tried>()?.tried ?? false;
