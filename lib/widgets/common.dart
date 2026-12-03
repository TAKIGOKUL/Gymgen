import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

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

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Btn kind;
  final IconData? icon;
  final bool expand, small;
  const AppButton(this.label, {super.key, required this.onTap, this.kind = Btn.primary, this.icon, this.expand = false, this.small = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = switch (kind) {
      Btn.primary => (accentFill, Colors.white),
      Btn.dark => (c.ink, c.bg),
      Btn.outline => (Colors.transparent, c.ink),
      Btn.light => (cream, night),
    };
    final r = BorderRadius.circular(small ? 12 : 16);
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: r, side: kind == Btn.outline ? BorderSide(color: c.ink.withValues(alpha: 0.28)) : BorderSide.none),
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: small ? 44 : 54),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: small ? 14 : 18),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: expand && icon != null && !small ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
                children: [
                  Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(fg, size: small ? 13 : 15))),
                  if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: small ? 17 : 20, color: fg)],
                ],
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
    decoration: BoxDecoration(color: bg ?? context.c.surface, borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: T.label(fg ?? context.c.ink)),
  );
}

class Choice extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback onTap;
  const Choice(this.text, {super.key, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? c.ink : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? c.ink : c.ink.withValues(alpha: 0.24))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Text(text, style: T.title(on ? c.bg : c.ink, size: 13))]),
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
    child: Row(children: [
      for (final (v, label) in options) Padding(padding: const EdgeInsets.only(right: 8), child: Choice(label, on: v == value, onTap: () => onChanged(v))),
    ]),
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
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(99)),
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
                    decoration: BoxDecoration(color: v == value ? c.ink : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: T.title(v == value ? c.bg : c.ink, size: 13))),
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
        Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(color: _tones[p.id.codeUnits.fold(0, (a, b) => a + b) % _tones.length], borderRadius: BorderRadius.circular(size * 0.32)),
          child: ExcludeSemantics(child: Text(p.initials, style: T.title(Colors.white, size: size * 0.34))),
        ),
        if (dot != null)
          Positioned(right: -3, bottom: -3, child: Container(width: 14, height: 14, decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: context.c.bg, width: 2)))),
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
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.line))),
        child: Row(
          children: [
            if (lead != null) ...[lead!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.title(c.ink)),
                  if (sub != null && sub!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub!, style: T.body(c.muted, size: 13))),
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
    width: 42,
    height: 42,
    decoration: BoxDecoration(color: context.c.surface, borderRadius: BorderRadius.circular(13)),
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
  Widget build(BuildContext context) => Material(
    color: color ?? context.c.card,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color == null ? context.c.line : Colors.transparent)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
  );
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
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final w in children) Padding(padding: const EdgeInsets.only(right: 12), child: SizedBox(width: width, child: w)),
    ]),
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
    child: AppButton(open ? 'Show less' : 'Load more ($total in total)', kind: Btn.outline, small: true, expand: true, icon: open ? Icons.expand_less_rounded : Icons.expand_more_rounded, onTap: onTap),
  );
}

class SearchBox extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const SearchBox({super.key, required this.hint, required this.controller, required this.onChanged});
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: Icon(Icons.search_rounded, color: context.c.muted),
      suffixIcon: controller.text.isEmpty ? null : IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close_rounded), onPressed: () {
        controller.clear();
        onChanged('');
      }),
    ),
  );
}

class Head extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const Head(this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(text, style: T.h2(context.c.ink, size: 19))),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!, style: T.title(context.c.accent, size: 13))),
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
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: T.title(context.c.ink, size: 17)),
      const SizedBox(height: 4),
      Text(body, style: T.body(context.c.muted)),
    ]),
  );
}

/// Page with GYYD's heavy title and ruled header.
class TabPage extends StatelessWidget {
  final String title;
  final String? over;
  final List<Widget> actions, children;
  final Widget? below;
  final ScrollController? controller;
  const TabPage({super.key, required this.title, this.over, this.actions = const [], this.below, this.controller, required this.children});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 12, bottom: 14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ink.withValues(alpha: 0.35), width: 2))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: pad,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (over != null) Text(over!, style: T.title(c.accent, size: 13)),
                          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.h1(c.ink, size: 28)),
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
        Expanded(child: ListView(controller: controller, padding: const EdgeInsets.fromLTRB(0, 4, 0, 28), children: children)),
      ],
    );
  }
}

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
        onPressed: onTap,
        style: IconButton.styleFrom(backgroundColor: context.c.surface, fixedSize: const Size(46, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
        icon: Icon(icon, size: 21, color: context.c.ink),
      ),
    ),
  );
}

/// Pushed screen with a back button.
class SubPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? footer;
  const SubPage({super.key, required this.title, required this.children, this.footer});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: ToastHost(
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 8, 20, 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.c.ink.withValues(alpha: 0.35), width: 2))),
            child: Row(children: [
              const BackButton(),
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.h2(context.c.ink))),
            ]),
          ),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: children)),
          if (footer != null)
            Container(
              decoration: BoxDecoration(color: context.c.bg, border: Border(top: BorderSide(color: context.c.line))),
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
              child: footer,
            ),
        ],
      ),
    ),
  );
}

Future<V?> push<V>(BuildContext context, Widget page) => Navigator.of(context).push<V>(MaterialPageRoute(builder: (_) => page));

Future<V?> sheet<V>(BuildContext context, String title, WidgetBuilder builder) => showModalBottomSheet<V>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.c.bg,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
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
            Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: ctx.c.ink.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(2)))),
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Provider.of<AppState>(context);
    if (s.toastId != _seen) {
      final id = _seen = s.toastId;
      _text = s.toast;
      Future.delayed(const Duration(milliseconds: 2600), () {
        if (mounted && _seen == id) setState(() => _text = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: widget.child),
      Positioned(
        left: 20,
        right: 20,
        bottom: MediaQuery.paddingOf(context).bottom + 20,
        child: IgnorePointer(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _text == null
                ? const SizedBox.shrink()
                : Semantics(
                    liveRegion: true,
                    child: Container(
                      key: ValueKey(_seen),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(color: const Color(0xFF33302E), borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 10))]),
                      child: Text(_text!, style: T.title(cream, size: 14)),
                    ),
                  ),
          ),
        ),
      ),
    ],
  );
}

/// Placeholder artwork built from gym shapes. Swap for licensed photos later.
class Art extends StatelessWidget {
  final int seed;
  final Widget? child;
  final double? height;
  final double radius;
  const Art(this.seed, {super.key, this.child, this.height, this.radius = 20});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: ConstrainedBox(
      // Grows with large text instead of clipping the title.
      constraints: BoxConstraints(minHeight: height ?? 0, minWidth: double.infinity),
      child: CustomPaint(
        painter: _ArtPainter(seed),
        child: child == null ? null : Align(alignment: Alignment.bottomLeft, heightFactor: height == double.infinity ? null : 1, child: child),
      ),
    ),
  );
}

class _ArtPainter extends CustomPainter {
  final int seed;
  _ArtPainter(this.seed);
  static const _bg = [Color(0xFF2B2523), Color(0xFFB9240C), Color(0xFF24413A), Color(0xFF2B2523), Color(0xFF8A4B1D), Color(0xFF26323F)];
  static const _fg = [Color(0xFFEC3013), Color(0xFF2B1410), Color(0xFF7CC9AC), Color(0xFFE0A050), Color(0xFFF3E4CF), Color(0xFFEC3013)];

  @override
  void paint(Canvas canvas, Size size) {
    final i = seed % _bg.length;
    canvas.drawRect(Offset.zero & size, Paint()..color = _bg[i]);
    final r = max(size.height * 0.62, size.width * 0.3);
    final o = Offset(size.width * 0.82, size.height * (seed.isEven ? 0.28 : 0.42));
    final p = Paint()..color = _fg[i];
    // A loaded barbell seen from the end: plate, grooves, hub.
    canvas.drawCircle(o, r, p);
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.035
      ..color = _bg[i].withValues(alpha: 0.55);
    for (final k in [0.86, 0.6]) {
      canvas.drawCircle(o, r * k, groove);
    }
    canvas.drawCircle(o, r * 0.3, Paint()..color = _bg[i]);
    canvas.drawCircle(o, r * 0.16, Paint()..color = _fg[i].withValues(alpha: 0.7));
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xC0000000)]).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.seed != seed;
}

/// Front and back figure, coloured by days since each muscle was trained.
class BodyMap extends StatelessWidget {
  final Map<String, int?> age;
  const BodyMap(this.age, {super.key});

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
    child: SizedBox(height: 230, width: double.infinity, child: CustomPaint(painter: _BodyPainter(age, context.c))),
  );
}

class _BodyPainter extends CustomPainter {
  final Map<String, int?> age;
  final Palette c;
  _BodyPainter(this.age, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / 230;
    for (final back in [false, true]) {
      canvas.save();
      canvas.translate(size.width * (back ? 0.73 : 0.27), 0);
      canvas.scale(s);
      void part(String m, double x, double y, double w, double h, [double r = 8, double turn = 0]) {
        final paint = Paint()..color = BodyMap.tone(c, age[m]);
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(side * x, y);
          canvas.rotate(side * turn);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), Radius.circular(r)), paint);
          canvas.restore();
        }
      }

      final plain = Paint()..color = c.ink.withValues(alpha: 0.16);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 16), width: 25, height: 30), plain);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, 36), width: 13, height: 9), const Radius.circular(3)), plain);
      part('Shoulders', 31, 51, 21, 19, 10);
      if (back) {
        part('Back', 11, 61, 20, 34, 8, 0.08);
        part('Back', 10, 92, 17, 24, 8, 0.18);
      } else {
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
            child: Builder(builder: (context) {
              final d = DateTime(monday.year, monday.month, monday.day + i);
              final hit = s.visitedOn(p, d), isToday = d == s.today;
              return Semantics(
                label: '${dateText(d)}${hit ? ', visited' : ''}',
                excludeSemantics: true,
                child: Column(children: [
                  Text(_days[i].substring(0, 1), style: T.label(isToday ? (onDark ? cream : c.accent) : ink.withValues(alpha: 0.66), size: 12)),
                  const SizedBox(height: 6),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutBack,
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hit ? accentFill : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: hit ? accentFill : (isToday ? ink : ink.withValues(alpha: 0.2)), width: isToday ? 2 : 1.2),
                    ),
                    child: hit ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : Text('${d.day}', style: T.label(ink.withValues(alpha: 0.66), size: 12)),
                  ),
                ]),
              );
            }),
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
