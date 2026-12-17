import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Placeholder rows shown while the newest cloud state is still arriving.
/// Shapes use c.line, R.xl cards, R.full avatars and S.card padding.
class SkeletonList extends StatefulWidget {
  final int rows;
  const SkeletonList({super.key, this.rows = 4});

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: M.slow * 3)..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(R.xs)),
        );
    return Semantics(
      label: 'Loading',
      child: FadeTransition(
        opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
        child: Column(
          children: [
            for (var i = 0; i < widget.rows; i++)
              Container(
                margin: const EdgeInsets.only(bottom: S.gutter),
                padding: const EdgeInsets.all(S.card),
                decoration: BoxDecoration(
                  border: Border.all(color: c.line),
                  borderRadius: BorderRadius.circular(R.xl),
                ),
                child: Row(
                  children: [
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: c.line, shape: BoxShape.circle)),
                    const SizedBox(width: S.gutter),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [bar(i.isEven ? 140 : 110, 12), const SizedBox(height: R.s), bar(80, 10)],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
