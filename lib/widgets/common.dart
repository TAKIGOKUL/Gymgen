import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'surface.dart';

const pad = EdgeInsets.symmetric(horizontal: 20);
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
String dateText(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
String clockText(DateTime d) => '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
String agoText(DateTime d, DateTime now) {
  final m = now.difference(d).inMinutes;
  if (m < 1) return 'now';
  if (m < 60) return '$m min ago';
  if (m < 1440) return '${m ~/ 60} h ago';
  return m < 2880 ? 'yesterday' : dateText(d);
}

enum Btn { primary, dark, outline, light }

/// Counts taps on the shared controls by their label, for the "what people
/// use" numbers. The app sets [record]; widgets only call [wrap].
abstract final class Taps {
  static void Function(String id)? record;
  static VoidCallback? wrap(String id, VoidCallback? f) => f == null
      ? null
      : () {
          record?.call(id);
          f();
        };
}

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Btn kind;
  final IconData? icon;
  final bool expand, small;

  /// Icon before the label, both centred, instead of the icon at the far end.
  final bool lead;
  const AppButton(this.label, {super.key, required this.onTap, this.kind = Btn.primary, this.icon, this.expand = false, this.small = false, this.lead = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // Lime is kept for the one main action on a screen; small buttons are calmer.
    final (fill, fg) = switch (kind) {
      Btn.primary => small ? (fieldGradient, Colors.white) : (limeGradient, onLime),
      Btn.dark => (LinearGradient(colors: [c.ink, c.ink]), c.bg),
      Btn.outline => (c.isLight ? c.cardGradient : LinearGradient(colors: [c.surface, c.surface]), c.ink),
      Btn.light => (const LinearGradient(colors: [cream, cream]), night),
    };
    // Continuous corners; the small button's radius is the big one's minus
    // the difference in height, so the two look like the same family.
    final r = BorderRadius.circular(small ? R.m : R.l);
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: DecoratedBox(
        decoration: sq(
          gradient: fill,
          borderRadius: r,
          boxShadow: kind == Btn.primary && !small && onTap != null
              ? [BoxShadow(color: G.primary.withValues(alpha: 0.28), blurRadius: 20, offset: const Offset(0, 8))]
              : (kind == Btn.outline && onTap != null ? c.lift : null),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: RoundedSuperellipseBorder(borderRadius: r),
            onTap: Taps.wrap('button:$label', onTap),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: small ? 44 : 56),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: expand && icon != null && !small && !lead ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (icon != null && lead) ...[Icon(icon, size: small ? 18 : 22, color: fg), const SizedBox(width: 10)],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textHeightBehavior: const TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false),
                        style: T.title(fg, size: small ? 13 : 16),
                      ),
                    ),
                    if (icon != null && !lead) ...[const SizedBox(width: 8), Icon(icon, size: small ? 17 : 21, color: fg)],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color? bg, fg;
  const Tag(this.text, {super.key, this.bg, this.fg});
  const Tag.raw(this.text, this.bg, this.fg, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: bg ?? context.c.surface, borderRadius: BorderRadius.circular(R.full)),
    child: Text(text, style: T.label(fg ?? context.c.ink)),
  );
}

class Choice extends StatelessWidget {
  final String text;
  final bool on;
  final bool checkmark;
  final VoidCallback onTap;
  const Choice(this.text, {super.key, required this.on, required this.onTap, this.checkmark = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? c.ink : c.control,
        shape: StadiumBorder(side: BorderSide(color: on ? c.ink : c.outline)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: Taps.wrap('chip:$text', onTap),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (checkmark && on) ...[Icon(Icons.check_rounded, size: 15, color: c.bg), const SizedBox(width: 5)],
                Text(text, style: T.title(on ? c.bg : c.ink, size: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of choices that scrolls off the screen edge.
class ChoiceRow<V> extends StatelessWidget {
  final List<(V, String)> options;
  final V value;
  final ValueChanged<V> onChanged;
  const ChoiceRow({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: pad,
    child: Row(
      children: [
        for (final (v, label) in options)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Choice(label, on: v == value, onTap: () => onChanged(v)),
          ),
      ],
    ),
  );
}

class Segments<V> extends StatelessWidget {
  final List<(V, String)> options;
  final V value;
  final ValueChanged<V> onChanged;
  const Segments({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.full)),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                selected: v == value,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: v == value ? c.ink : Colors.transparent, borderRadius: BorderRadius.circular(R.full)),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, maxLines: 1, style: T.title(v == value ? c.bg : c.ink, size: 13)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const _tones = [Color(0xFF4F6FA8), Color(0xFFA3476D), Color(0xFF8F5A3E), Color(0xFF3F7E67), Color(0xFF9A6420), Color(0xFF3F7A91), Color(0xFF66743A)];

class Avatar extends StatelessWidget {
  final Person p;
  final double size;
  final Color? dot;
  const Avatar(this.p, {super.key, this.size = 42, this.dot});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        // A photo is painted as the tile itself: no coloured backing to show at the edges.
        if (p.photo != null && !p.initialsOnly)
          Container(
            width: size,
            height: size,
            decoration: sq(
              borderRadius: BorderRadius.circular(size * 0.32),
              image: DecorationImage(
                image: ResizeImage(FileImage(File(p.photo!)), width: (size * 3).round(), policy: ResizeImagePolicy.fit),
                fit: BoxFit.cover,
                alignment: Alignment.center,
                onError: (_, _) {},
              ),
            ),
          )
        else
          Container(
            alignment: Alignment.center,
            decoration: sq(color: _tones[p.id.codeUnits.fold(0, (a, b) => a + b) % _tones.length], borderRadius: BorderRadius.circular(size * 0.32)),
            child: ExcludeSemantics(
              child: Text(p.initials, style: T.title(Colors.white, size: size * 0.34)),
            ),
          ),
        if (dot != null)
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: dot,
                shape: BoxShape.circle,
                border: Border.all(color: context.c.bg, width: 2),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Standard list line: avatar or icon, two lines of text, something on the right.
class Line extends StatelessWidget {
  final Widget? lead, trail;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final bool last;
  const Line({super.key, this.lead, required this.title, this.sub, this.trail, this.onTap, this.last = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: Taps.wrap('row:$title', onTap),
      child: Container(
        constraints: BoxConstraints(minHeight: sub == null || sub!.isEmpty ? 56 : 64),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            if (lead != null) ...[lead!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.title(c.ink)),
                  if (sub != null && sub!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sub!, style: T.body(c.muted, size: 13)),
                    ),
                ],
              ),
            ),
            if (trail != null) ...[const SizedBox(width: 10), trail!] else if (onTap != null) Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}

class IconTile extends StatelessWidget {
  final IconData icon;
  const IconTile(this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: sq(color: context.c.surface, borderRadius: BorderRadius.circular(R.m)),
    child: Icon(icon, size: 20, color: context.c.ink),
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.onTap});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: color == null && Theme.of(context).brightness == Brightness.light
        ? sq(
            gradient: context.c.cardGradient,
            borderRadius: BorderRadius.circular(R.xl),
            boxShadow: softShadow,
            border: Border.all(color: const Color(0x1A4CAE38)),
          )
        : sq(color: color ?? context.c.card, borderRadius: BorderRadius.circular(R.xl)),
    child: Material(
      color: Colors.transparent,
      shape: squircle(R.xl),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

const softShadow = [BoxShadow(color: Color(0x2422601F), blurRadius: 22, offset: Offset(0, 6)), BoxShadow(color: Color(0x0A22601F), blurRadius: 3, offset: Offset(0, 1))];

/// The one rich surface on a screen: field green with a lime glow.
class Hero2 extends StatelessWidget {
  final Widget child;
  const Hero2({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: sq(
      gradient: fieldGradient,
      borderRadius: BorderRadius.circular(R.xl),
      boxShadow: const [BoxShadow(color: Color(0x2622601F), blurRadius: 22, offset: Offset(0, 6))],
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment.topRight, radius: 1.0, colors: [Color(0x6666E048), Color(0x0066E048)], stops: [0, 0.75]),
      ),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  );
}

/// A person's name in script with a living gradient.
class ScriptName extends StatelessWidget {
  final String text;
  final double size;
  const ScriptName(this.text, {super.key, this.size = 38});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(colors: dark ? const [lime, ember] : const [G.forest, G.primary, Color(0xFF8A6A00)]).createShader(r),
      // Script letters overhang their box, so leave room on both sides.
      child: Padding(
        padding: const EdgeInsets.only(left: 2, right: 8),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.script(Colors.white, size: size),
        ),
      ),
    );
  }
}

/// Sideways row that runs off the screen edge. Grows with large text.
class Carousel extends StatelessWidget {
  final List<Widget> children;
  final double width;
  const Carousel({super.key, required this.children, required this.width});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.only(left: 20, right: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final w in children)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(width: width, child: w),
          ),
      ],
    ),
  );
}

class LoadMore extends StatelessWidget {
  final bool open;
  final int total;
  final VoidCallback onTap;
  const LoadMore({super.key, required this.open, required this.total, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: AppButton(
      open ? 'Show less' : 'Load more ($total in total)',
      kind: Btn.outline,
      small: true,
      expand: true,
      icon: open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
      onTap: onTap,
    ),
  );
}

class SearchBox extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  const SearchBox({super.key, required this.hint, required this.controller, required this.onChanged, this.focusNode});
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear search',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                controller.clear();
                onChanged('');
              },
            ),
    ),
  );
}

class Head extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final double top;
  const Head(this.text, {super.key, this.action, this.onAction, this.top = S.section});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: S.gutter),
    child: Row(
      children: [
        Expanded(child: Text(text, style: T.h2(context.c.ink, size: 20))),
        if (action != null)
          TextButton(
            onPressed: Taps.wrap('link:${action ?? text}', onAction),
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(48, 40)),
            child: Text(action!, style: T.title(context.c.good, size: 14)),
          ),
      ],
    ),
  );
}

class Empty extends StatelessWidget {
  final String title, body;
  const Empty(this.title, this.body, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: T.title(context.c.ink, size: 17)),
        const SizedBox(height: 4),
        Text(body, style: T.body(context.c.muted)),
      ],
    ),
  );
}

/// Page with GYYD's heavy title and ruled header.
class TabPage extends StatelessWidget {
  final String title;
  final String? over;
  final List<Widget> actions, children;
  final Widget? below;
  final ScrollController? controller;

  /// Draws [script] after [title] in script lettering.
  final String? script;

  /// Makes the title a button, with a small arrow, such as to switch gyms.
  final VoidCallback? onTitle;
  final ScrollPhysics? physics;
  final Widget? leading;
  const TabPage({super.key, required this.title, this.script, this.over, this.leading, this.actions = const [], this.below, this.controller, this.onTitle, this.physics, required this.children});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return DecoratedBox(
      decoration: const BoxDecoration(),
      child: Matte(
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(
                  top: topGap(context),
                  bottom: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: pad,
                      child: Row(
                        children: [
                          if (leading != null) ...[leading!, const SizedBox(width: 12)],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (over != null)
                                  // The line above the title (the gym's name) also opens the switcher.
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: onTitle,
                                    child: Text(over!, style: T.title(c.accent, size: 13)),
                                  ),
                                if (script == null && onTitle != null)
                                  Semantics(
                                    button: true,
                                    label: '$title, switch',
                                    excludeSemantics: true,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(R.m),
                                      onTap: onTitle,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerLeft,
                                              child: Text(title, maxLines: 1, style: T.h1(c.ink, size: 28)),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(Icons.keyboard_arrow_down_rounded, color: c.ink, size: 26),
                                        ],
                                      ),
                                    ),
                                  )
                                else if (script == null)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(title, maxLines: 1, style: T.h1(c.ink, size: 28)),
                                  )
                                else
                                  Semantics(
                                    label: '$title $script'.trim(),
                                    button: onTitle != null,
                                    excludeSemantics: true,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: onTitle,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment: CrossAxisAlignment.baseline,
                                          textBaseline: TextBaseline.alphabetic,
                                          children: [
                                            if (title.isNotEmpty) ...[Text(title, style: T.h1(c.ink, size: 28)), const SizedBox(width: 8)],
                                            ScriptName(script!),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          ...actions,
                        ],
                      ),
                    ),
                    if (below != null) ...[const SizedBox(height: 14), below!],
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: controller,
                  physics: physics,
                  padding: EdgeInsets.fromLTRB(0, 10, 0, 24 + (MediaQuery.paddingOf(context).bottom < 100 ? 100 : MediaQuery.paddingOf(context).bottom)),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The top bar's frosted square buttons, as on the Shop header.
ButtonStyle glassIcon(BuildContext context, {Color? fill}) {
  final light = context.c.isLight;
  final ink = context.c.ink;
  return IconButton.styleFrom(
    backgroundColor: fill ?? (light ? ink.withValues(alpha: .06) : Colors.white.withValues(alpha: .16)),
    fixedSize: const Size(48, 48),
    shape: glassShape(context),
  );
}

/// The outline of the top bar's icon buttons; tiles that sit with them share it.
OutlinedBorder glassShape(BuildContext context) => RoundedSuperellipseBorder(
  borderRadius: BorderRadius.circular(R.l),
  side: BorderSide(color: context.c.isLight ? context.c.ink.withValues(alpha: .14) : Colors.white.withValues(alpha: .28)),
);

class RoundIcon extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  final int badge;
  const RoundIcon(this.icon, {super.key, required this.tip, required this.onTap, this.badge = 0});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Badge(
      isLabelVisible: badge > 0,
      label: Text('$badge'),
      backgroundColor: accentFill,
      textColor: Colors.white,
      child: IconButton(
        tooltip: tip,
        onPressed: Taps.wrap('icon:$tip', onTap),
        style: glassIcon(context),
        icon: Icon(icon, size: 22, color: context.c.ink),
      ),
    ),
  );
}

/// Pushed screen with a back button.
class SubPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? footer;
  final Widget? pinned;
  final List<Widget> actions;
  final String? subtitle;
  final VoidCallback? onTitle, onTitleLong;
  final ScrollController? controller;

  /// Chat-style: newest item at the bottom, list stays pinned there.
  final bool reverse;
  final double side;
  const SubPage({
    super.key,
    this.reverse = false,
    this.side = 20,
    required this.title,
    required this.children,
    this.footer,
    this.pinned,
    this.actions = const [],
    this.subtitle,
    this.onTitle,
    this.onTitleLong,
    this.controller,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    body: ToastHost(
      child: Matte(
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 8, 20, 6),
                child: Row(
                  children: [
                    const BackButton(),
                    Expanded(
                      child: Semantics(
                        button: onTitle != null,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onTitle,
                          onLongPress: onTitleLong,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.h2(context.c.ink, size: 20)),
                              if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(context.c.muted, size: 12)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              if (pinned != null) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 4), child: pinned),
              Expanded(
                // Chats sit on a lighter, green-tinted panel of their own.
                child: Container(
                  margin: reverse ? const EdgeInsets.fromLTRB(10, 4, 10, 6) : EdgeInsets.zero,
                  clipBehavior: reverse ? Clip.antiAlias : Clip.none,
                  decoration: reverse ? sq(color: chatPanel(context), borderRadius: BorderRadius.circular(R.xl)) : null,
                  child: ListView(
                    controller: controller,
                    reverse: reverse,
                    keyboardDismissBehavior: reverse ? ScrollViewKeyboardDismissBehavior.onDrag : ScrollViewKeyboardDismissBehavior.manual,
                    padding: reverse ? EdgeInsets.fromLTRB(side, 12, side, 8) : EdgeInsets.fromLTRB(side, 8, side, 32),
                    children: reverse ? children.reversed.toList() : children,
                  ),
                ),
              ),
              if (footer != null)
                Container(
                  decoration: BoxDecoration(color: context.c.bg, boxShadow: softShadow),
                  padding: EdgeInsets.fromLTRB(side, 10, side, 10 + MediaQuery.paddingOf(context).bottom),
                  child: footer,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The lighter backdrop behind chat messages (circles and broadcasts).
Color chatPanel(BuildContext context) => context.c.isLight ? const Color(0xFFEFFBF5) : Color.alphaBlend(const Color(0xFF3E8A2E).withValues(alpha: 0.16), context.c.card);

class FastPageRoute<V> extends MaterialPageRoute<V> {
  FastPageRoute({required super.builder, super.fullscreenDialog, super.settings});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 340);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);
}

Future<V?> push<V>(BuildContext context, Widget page) => Navigator.of(context).push<V>(FastPageRoute(builder: (_) => page));

Future<V?> sheet<V>(BuildContext context, String title, WidgetBuilder builder) => showModalBottomSheet<V>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.c.bg,
  shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.xxl))),
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(color: ctx.c.ink.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text(title, style: T.h2(ctx.c.ink, size: 24)),
            const SizedBox(height: 12),
            builder(ctx),
          ],
        ),
      ),
    ),
  ),
);

/// Asks for explicit confirmation before an irreversible or critical operation.
Future<bool> confirmAction(BuildContext context, {required String title, required String message, required String confirm, String cancel = 'Cancel', bool destructive = true}) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: d.c.card,
        shape: squircle(R.xl),
        title: Text(title, style: T.h2(d.c.ink, size: 20)),
        content: Text(message, style: T.body(d.c.muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(cancel, style: T.title(d.c.muted, size: 14)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(confirm, style: T.title(destructive ? d.c.bad : d.c.good, size: 14)),
          ),
        ],
      ),
    ) ==
    true;

/// Shows [AppState.toast] above whatever screen is open.
class ToastHost extends StatefulWidget {
  final Widget child;
  const ToastHost({super.key, required this.child});
  @override
  State<ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<ToastHost> {
  late int _seen = context.read<AppState>().toastId;
  String? _text;
  (String, VoidCallback)? _action;
  int? _left;
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _syncToast(int id, AppState s) {
    _seen = id;
    _tick?.cancel();
    _text = s.toast;
    _action = s.toastAction;
    final secs = s.toastSeconds;
    if (secs != null && secs > 0 && _action != null) {
      _left = secs;
      _tick = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _seen != id) {
          t.cancel();
          return;
        }
        if ((_left ?? 1) <= 1) {
          t.cancel();
          setState(() {
            _text = null;
            _left = null;
          });
        } else {
          setState(() => _left = _left! - 1);
        }
      });
    } else {
      _left = null;
      _tick = Timer(Duration(milliseconds: _action == null ? 2600 : 4500), () {
        if (mounted && _seen == id) setState(() => _text = null);
      });
    }
  }

  static final _problem = RegExp(r"^(Enter|Pick|Please|Wrong|Add |Could|Can't|Cannot|No |Not |Fix|Check|Only|Sign out|This |That |Choose|Set |Complete|Too )", caseSensitive: false);

  Widget _toast(BuildContext context) {
    final bad = _problem.hasMatch(_text!);
    final tint = bad ? const Color(0xFFFBBF24) : lime;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey(_seen),
        padding: EdgeInsets.fromLTRB(12, 10, _action == null ? 16 : 4, 10),
        decoration: sq(
          color: G.base.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(R.xl),
          border: Border.all(color: tint.withValues(alpha: 0.35)),
          boxShadow: [BoxShadow(color: shade(0.3), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: tint.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: Icon(bad ? Icons.error_outline_rounded : Icons.check_rounded, size: 18, color: tint),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(_text!, style: T.title(cream, size: 14))),
            if (_action != null)
              TextButton(
                onPressed: () {
                  final a = _action!.$2;
                  _tick?.cancel();
                  setState(() {
                    _text = null;
                    _left = null;
                  });
                  a();
                },
                child: Text(_left == null ? _action!.$1 : '${_action!.$1} (${_left}s)', style: T.title(lime, size: 14)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watch only toastId so background routes do not rebuild on unrelated state changes.
    final id = context.select((AppState s) => s.toastId);
    if (id != _seen) _syncToast(id, context.read<AppState>());
    return Stack(
      children: [
        Positioned.fill(child: RepaintBoundary(child: widget.child)),
        // At the top, clear of the buttons at the bottom; taps pass straight through it
        // unless it carries an action.
        Positioned(
          left: 16,
          right: 16,
          top: topGap(context) + 4,
          child: IgnorePointer(
            ignoring: _text == null || _action == null,
            child: AnimatedSwitcher(
              // In quickly, out slowly.
              duration: const Duration(milliseconds: 160),
              reverseDuration: const Duration(milliseconds: 900),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInOut,
              transitionBuilder: (w, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, -0.35), end: Offset.zero).animate(a),
                  child: w,
                ),
              ),
              layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
              child: _text == null ? const SizedBox.shrink() : _toast(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// Placeholder artwork built from gym shapes. Swap for licensed photos later.
class Art extends StatelessWidget {
  final int seed;
  final Widget? child;
  final double? height;
  final double radius;

  /// 0 to 1: the plate's rings growing in, one after another.
  final double grow;

  /// 0 to 1: the rings rippling outward until the plate fills the screen.
  final double burst;

  /// Optional outline drawn over the card's edge.
  final Color? border;

  /// Darkens the art under the text, for small cards.
  final bool quiet;
  const Art(this.seed, {super.key, this.child, this.height, this.radius = R.l, this.grow = 1, this.burst = 0, this.border, this.quiet = false});
  @override
  Widget build(BuildContext context) {
    final art = _art();
    if (border == null) return art;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: border!.withValues(alpha: border!.a * .7), width: 1.2),
        ),
      ),
      child: art,
    );
  }

  Widget _art() => ClipRSuperellipse(
    borderRadius: BorderRadius.circular(radius),
    child: ConstrainedBox(
      // Grows with large text instead of clipping the title.
      constraints: BoxConstraints(minHeight: height ?? 0, minWidth: double.infinity),
      child: CustomPaint(
        painter: _ArtPainter(seed, grow, burst),
        child: child == null
            ? null
            : DecoratedBox(
                decoration: quiet
                    ? const BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [Color(0xCC000000), Color(0x80000000), Color(0x40000000)]),
                      )
                    : const BoxDecoration(),
                child: Align(alignment: Alignment.bottomLeft, heightFactor: height == double.infinity ? null : 1, child: child),
              ),
      ),
    ),
  );
}

class _ArtPainter extends CustomPainter {
  final int seed;
  final double grow, burst;
  _ArtPainter(this.seed, [this.grow = 1, this.burst = 0]);
  static const _bg = [G.base, G.fill, Color(0xFF123A3A), Color(0xFF33290F), Color(0xFF2C4A12), G.abyss];
  static const _fg = [G.signature, G.base, Color(0xFF7BD6C0), Color(0xFFFFC15A), G.pale, G.bright];

  static double _span(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final i = seed % _bg.length;
    canvas.drawRect(Offset.zero & size, Paint()..color = _bg[i]);
    final r = max(size.height * 0.62, size.width * 0.3);
    final o = Offset(size.width * 0.82, size.height * (seed.isEven ? 0.28 : 0.42));
    // Far enough that a circle this big covers the whole screen.
    final far = [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)].map((p) => (p - o).distance).reduce(max) * 1.05;
    // Each ring's radius: grows in from nothing, then ripples out past the edges.
    // Outer rings move first and the hub follows, so they sweep out one by one.
    double ring(int j, double k) {
      final g = Curves.easeOutBack.transform(_span(grow, j * 0.12, 0.52 + j * 0.12));
      final b = Curves.easeInOutCubic.transform(_span(burst, 0.04 + j * 0.1, 0.55 + j * 0.1));
      final base = r * k * g;
      return base + (far - base) * b;
    }

    final p = Paint()..color = _fg[i];
    // A loaded barbell seen from the end: plate, grooves, hub.
    canvas.drawCircle(o, ring(0, 1), p);
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.035
      ..color = _bg[i].withValues(alpha: 0.55);
    for (final (j, k) in [(1, 0.86), (2, 0.6)]) {
      canvas.drawCircle(o, ring(j, k), groove);
    }
    canvas.drawCircle(o, ring(3, 0.3), Paint()..color = _bg[i]);
    canvas.drawCircle(o, ring(4, 0.16), Paint()..color = _fg[i].withValues(alpha: 0.7));
    // Opening ripples: thin rings spread from the hub and fade, like a drop in water.
    if (burst == 0) {
      for (var q = 0; q < 3; q++) {
        final ph = _span(grow, q * 0.1, 0.42 + q * 0.1);
        if (ph <= 0 || ph >= 1) continue;
        canvas.drawCircle(
          o,
          r * 1.35 * Curves.easeOutCubic.transform(ph),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.02 * (1 - ph) + 1
            ..color = _fg[i].withValues(alpha: 0.6 * (1 - ph)),
        );
      }
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0x00000000),
            G.abyss.withValues(alpha: 0.78 * (1 - burst)),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.seed != seed || old.grow != grow || old.burst != burst;
}

/// Front and back figure, coloured by days since each muscle was trained.
class BodyMap extends StatelessWidget {
  final Map<String, int?> age;

  /// 230 by default; double.infinity fills the space it is given.
  final double height;
  const BodyMap(this.age, {super.key, this.height = 230});

  static Color tone(Palette c, int? days) => days == null || days > 6
      ? c.ink.withValues(alpha: 0.16)
      : days <= 1
      ? c.accent
      : days <= 3
      ? c.accent.withValues(alpha: 0.62)
      : c.accent.withValues(alpha: 0.34);

  @override
  Widget build(BuildContext context) => Semantics(
    label: age.entries.map((e) => '${e.key}: ${e.value == null ? 'not trained yet' : '${e.value} days ago'}').join(', '),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _BodyPainter((m) => tone(context.c, age[m]), context.c.ink.withValues(alpha: 0.16))),
    ),
  );
}

/// One front-view figure with the worked muscles lit, for dark artwork.
class BodyFocus extends StatelessWidget {
  final Set<String> muscles;
  final double height;
  const BodyFocus(this.muscles, {super.key, this.height = 220});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: height * 0.56,
      child: CustomPaint(
        painter: _BodyPainter((m) => muscles.contains(m) ? lime : cream.withValues(alpha: 0.30), cream.withValues(alpha: 0.30), front: true, glow: muscles, outline: G.abyss.withValues(alpha: 0.72)),
      ),
    ),
  );
}

class _BodyPainter extends CustomPainter {
  final Color Function(String muscle) tone;
  final Color base;
  final Color? outline;
  final bool front;
  final Set<String> glow;
  _BodyPainter(this.tone, this.base, {this.front = false, this.glow = const {}, this.outline});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / 230;
    for (final back in front ? [false] : [false, true]) {
      canvas.save();
      canvas.translate(
        size.width *
            (front
                ? 0.5
                : back
                ? 0.73
                : 0.27),
        0,
      );
      canvas.scale(s);
      void drawShape(RRect shape, Paint fill, {bool lit = false}) {
        if (outline != null) {
          canvas.drawRRect(shape.inflate(1.4), Paint()..color = outline!);
        }
        canvas.drawRRect(shape, fill);
        if (lit) {
          canvas.drawRRect(shape.deflate(2.2), Paint()..color = cream.withValues(alpha: 0.32));
        }
      }

      void part(String m, double x, double y, double w, double h, [double r = 8, double turn = 0]) {
        final lit = glow.contains(m);
        final paint = Paint()..color = tone(m);
        final halo = lit
            ? (Paint()
                ..color = tone(m).withValues(alpha: 0.6)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8))
            : null;
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(side * x, y);
          canvas.rotate(side * turn);
          final shape = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), Radius.circular(r));
          if (halo != null) canvas.drawRRect(shape, halo);
          drawShape(shape, paint, lit: lit);
          canvas.restore();
        }
      }

      final plain = Paint()..color = base;
      final head = Rect.fromCenter(center: const Offset(0, 16), width: 25, height: 30);
      if (outline != null) canvas.drawOval(head.inflate(1.4), Paint()..color = outline!);
      canvas.drawOval(head, plain);
      drawShape(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, 36), width: 13, height: 9), const Radius.circular(3)), plain);
      part('Shoulders', 31, 51, 21, 19, 10);
      if (back) {
        part('Back', 11, 61, 20, 34, 8, 0.08);
        part('Back', 10, 92, 17, 24, 8, 0.18);
      } else {
        // Show upper lat silhouettes on the front figure too so Back/Pull days light up clearly.
        if (glow.contains('Back')) {
          part('Back', 23, 66, 9, 28, 4, -0.14);
        }
        part('Chest', 11, 57, 20, 25, 8);
        for (final y in [77.0, 89.0, 101.0]) {
          part('Core', 7, y, 12, 10, 3);
        }
        part('Core', 18, 89, 7, 32, 4);
      }
      part('Arms', 38, 78, 13, 32, 7, -0.14);
      part('Arms', 44, 112, 11, 32, 6, -0.14);
      part('Legs', 11, back ? 120 : 119, 19, 17, 8);
      part('Legs', 12, 154, 19, 46, 9, -0.03);
      part('Legs', 13, 200, 14, 40, 7);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BodyPainter old) => true;
}

/// Seven days: filled when visited, ring for today.
class WeekStrip extends StatelessWidget {
  final Person p;
  final bool onDark;
  const WeekStrip(this.p, {super.key, this.onDark = false});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final ink = onDark ? cream : c.ink;
    final monday = DateTime(s.today.year, s.today.month, s.today.day - s.today.weekday + 1);
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(
              builder: (context) {
                final d = DateTime(monday.year, monday.month, monday.day + i);
                final hit = s.visitedOn(p, d), isToday = d == s.today;
                return Semantics(
                  label: '${dateText(d)}${hit ? ', visited' : ''}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      Text(_days[i].substring(0, 1), style: T.label(isToday ? (onDark ? cream : c.accent) : ink.withValues(alpha: 0.66), size: 12)),
                      const SizedBox(height: 6),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutBack,
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: hit ? (onDark ? lime : accentFill) : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(color: hit ? (onDark ? lime : accentFill) : (isToday ? ink : ink.withValues(alpha: 0.2)), width: isToday ? 2 : 1.2),
                        ),
                        child: hit ? Icon(Icons.check_rounded, size: 18, color: onDark ? onLime : Colors.white) : Text('${d.day}', style: T.label(ink.withValues(alpha: 0.66), size: 12)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

void buzz() => HapticFeedback.mediumImpact();

/// Very large headline numbers are already readable, so they do not grow with
/// the phone's text size. Everything else does.
class Fixed extends StatelessWidget {
  final Widget child;
  final double max;
  const Fixed({super.key, required this.child, this.max = 1});
  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(maxScaleFactor: max, child: child);
}

/// A row of filter chips along the top of a list, like the ones on the
/// YouTube home page: one choice at a time, the chosen one filled.
class FilterChips<V> extends StatelessWidget {
  final List<(V, String)> options;
  final V value;
  final ValueChanged<V> onChanged;
  const FilterChips({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: S.edge),
        children: [
          for (final (v, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                selected: v == value,
                child: Material(
                  color: v == value ? c.ink : c.control,
                  elevation: v != value && c.isLight ? 1.5 : 0,
                  shadowColor: const Color(0x6622601F),
                  borderRadius: BorderRadius.circular(R.s + 2),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(R.s + 2),
                    onTap: () => onChanged(v),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Center(child: Text(label, style: T.title(v == value ? c.bg : c.ink, size: 14))),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The matte grain behind a page, when it is turned on in Settings. The
/// painter is swapped, never the widget, so pages keep their state.
class Matte extends StatelessWidget {
  final Widget child;
  const Matte({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final on = context.select((AppState s) => s.grain);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = context.c.bg;
    return RepaintBoundary(
      child: CustomPaint(
        isComplex: true,
        painter: BackdropPainter(screen: MediaQuery.sizeOf(context), ratio: MediaQuery.devicePixelRatioOf(context), bg: bg, glow: context.c.glow, dark: dark, grain: on),
        child: child,
      ),
    );
  }
}


/// Space above a page's own top bar.
double topGap(BuildContext context) => MediaQuery.paddingOf(context).top + 10;

/// Space under the floating bottom bar. Full screen hides the gesture bar, so without
/// this the bar would sit on the rounded screen corners.
double navGap(BuildContext context) {
  final b = MediaQuery.paddingOf(context).bottom;
  return b > 0 ? b + 22 : 34;
}
