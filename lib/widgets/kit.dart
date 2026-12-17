import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Standard component kit (Nothing-style layout, GymGen palette).
/// Flat bordered surfaces, caps labels, pill actions, no shadows.

/// Small muted ALL-CAPS label that names a group (tertiary layer).
class KitLabel extends StatelessWidget {
  final String text;
  const KitLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: T.label(context.c.muted, size: 11).copyWith(letterSpacing: 1.4));
}

/// Flat card: surface fill, 1px line border, radius 16, no shadow.
class KitCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const KitCard({super.key, required this.child, this.padding = const EdgeInsets.all(S.card), this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.line));
    return Material(
      color: c.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Outlined pill action (secondary button), min height 44.
class KitPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const KitPill(this.icon, this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: c.outline)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: c.ink),
                const SizedBox(width: 6),
                Flexible(child: Text(label, style: T.label(c.ink, size: 13), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Discrete segmented progress: square blocks with 2px gaps.
class KitSegments extends StatelessWidget {
  final int filled, total;
  final Color? color;
  const KitSegments({super.key, required this.filled, required this.total, this.color});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(child: Container(height: 8, color: i < filled ? (color ?? c.accent) : c.line)),
        ],
      ],
    );
  }
}
