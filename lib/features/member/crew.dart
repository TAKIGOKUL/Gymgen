import 'package:flutter/material.dart';

import '../../logic/insights.dart';

import 'package:flutter/services.dart';
import '../../widgets/circle_add_icon.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/common.dart';
import '../../widgets/photo.dart';
import 'notifications.dart';
import 'people.dart';
import 'you.dart';

class CrewTab extends StatelessWidget {
  const CrewTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return TabPage(
      title: 'Gym circles',
      actions: [CircleAddButton(tip: 'New gym circle', onTap: () => newCrewSheet(context))],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Buddies(),
              Head(
                s.unread > 0 ? 'Gym announcements, ${s.unread} new' : 'Gym announcements',
                action: s.myNews.length > 1 ? 'See all' : null,
                onAction: () => push(context, const NewsPage()),
              ),
              if (s.myNews.isEmpty)
                Text('Nothing from your gym yet.', style: T.body(context.c.muted))
              else
                NewsCard(s.myNews.first, onTap: () => push(context, const NewsPage())),
            ],
          ),
        ),
      ],
    );
  }
}

void newCrewSheet(BuildContext context) {
  final s = context.read<AppState>();
  final name = TextEditingController();
  final picked = <String>{};
  var requireApproval = true;
  String? photo;
  sheet(
    context,
    'New gym circle',
    (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final eligible = s.circleMates;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () async {
                    final p = await pickPhoto(context, 'circles');
                    if (p != null) set(() => photo = p);
                  },
                  child: Container(
                    width: 52,
                    height: 52,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: ctx.c.surface, shape: BoxShape.circle),
                    child: photo == null ? Icon(Icons.add_a_photo_outlined, color: ctx.c.muted) : LocalPhoto(photo!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: name,
                    maxLength: 24,
                    onChanged: (_) => set(() {}),
                    decoration: const InputDecoration(labelText: 'Circle name', hintText: 'Evening lifters'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: accentFill,
              title: Text('Require approval to join', style: T.title(ctx.c.ink)),
              subtitle: Text(
                requireApproval ? 'Invited buddies must accept first (like WhatsApp)' : 'Selected buddies join right away',
                style: T.body(ctx.c.muted, size: 12),
              ),
              value: requireApproval,
              onChanged: (v) => set(() => requireApproval = v),
            ),
            const SizedBox(height: 6),
            if (eligible.isEmpty) ...[
              Text('Accept buddies first', style: T.title(ctx.c.ink)),
              const SizedBox(height: 4),
              Text(
                'Only people who accepted your request on the Gym buddies page can be added to a circle or messaged.',
                style: T.body(ctx.c.muted, size: 13),
              ),
              const SizedBox(height: 12),
              AppButton(
                'Open Gym buddies',
                expand: true,
                kind: Btn.outline,
                onTap: () {
                  Navigator.pop(ctx);
                  push(context, const FindMatesPage());
                },
              ),
            ] else ...[
              Text('Select accepted buddies (up to 5)', style: T.title(ctx.c.ink)),
              SizedBox(
                height: 220,
                child: ListView(
                  children: [
                    for (final p in eligible)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: accentFill,
                        checkColor: cream,
                        value: picked.contains(p.id),
                        title: Text(p.name, style: T.title(ctx.c.ink)),
                        subtitle: p.isTrainer ? Text('Trainer', style: T.body(ctx.c.muted, size: 12)) : null,
                        onChanged: picked.length >= 5 && !picked.contains(p.id) ? null : (_) => set(() => picked.remove(p.id) || picked.add(p.id)),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            AppButton(
              requireApproval && picked.isNotEmpty ? 'Create & send invites' : 'Create circle',
              expand: true,
              onTap: name.text.trim().isEmpty || (eligible.isEmpty && picked.isEmpty)
                  ? null
                  : () {
                      s.addCrew(name.text, picked.toList(), requireApproval: requireApproval, photo: photo);
                      Navigator.pop(ctx);
                    },
            ),
          ],
        );
      },
    ),
  );
}

void inviteCircleSheet(BuildContext context, Crew crew) {
  final s = context.read<AppState>();
  final picked = <String>{};
  final remaining = (6 - crew.members.length - crew.invited.length).clamp(0, 5);
  sheet(
    context,
    'Invite to ${crew.name}',
    (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final candidates = s.circleMates.where((p) => !crew.members.contains(p.id) && !crew.invited.contains(p.id)).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: accentFill,
              title: Text('Require approval to join', style: T.title(ctx.c.ink)),
              subtitle: Text(
                crew.requireApproval ? 'Invited buddies accept before joining' : 'Selected buddies join right away',
                style: T.body(ctx.c.muted, size: 12),
              ),
              value: crew.requireApproval,
              onChanged: (v) {
                s.setCircleApproval(crew, v);
                set(() {});
              },
            ),
            if (crew.invited.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Pending requests: ${crew.invited.map((id) => s.person(id).first).join(', ')}',
                style: T.body(ctx.c.muted, size: 12),
              ),
            ],
            const SizedBox(height: 8),
            if (candidates.isEmpty || remaining == 0) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  remaining == 0
                      ? 'This circle is full (up to 6 members).'
                      : 'Only accepted buddies from your Gym buddies page can be invited to a circle.',
                  style: T.body(ctx.c.muted),
                ),
              ),
              if (remaining > 0)
                AppButton(
                  'Open Gym buddies',
                  expand: true,
                  kind: Btn.outline,
                  onTap: () {
                    Navigator.pop(ctx);
                    push(context, const FindMatesPage());
                  },
                ),
            ] else ...[
              Text('Pick accepted buddies (up to $remaining)', style: T.title(ctx.c.ink)),
              SizedBox(
                height: 220,
                child: ListView(
                  children: [
                    for (final p in candidates)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: accentFill,
                        checkColor: cream,
                        value: picked.contains(p.id),
                        title: Text(p.name, style: T.title(ctx.c.ink)),
                        onChanged: picked.length >= remaining && !picked.contains(p.id)
                            ? null
                            : (_) => set(() => picked.remove(p.id) || picked.add(p.id)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppButton(
                crew.requireApproval ? 'Send circle invite${picked.length == 1 ? '' : 's'}' : 'Add to circle',
                expand: true,
                onTap: picked.isEmpty
                    ? null
                    : () {
                        for (final id in picked) {
                          s.inviteToCircle(crew, id);
                        }
                        Navigator.pop(ctx);
                      },
              ),
            ],
          ],
        );
      },
    ),
  );
}

class _Buddies extends StatelessWidget {
  const _Buddies();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.myCrews.isEmpty) {
      if (s.syncing) return const SkeletonList();
      return const Empty('No gym circles yet', 'Tap the button at the top right to create a circle and invite buddies.');
    }
    return Column(
      children: [
        for (final crew in s.myCrews)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Panel(
              onTap: () => push(context, CrewPage(crew)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CrewIcon(crew, size: 36),
                      const SizedBox(width: 10),
                      Expanded(child: Text(crew.name, style: T.h2(c.ink, size: 20))),
                      Text('${s.crewPercent(crew)}%', style: T.h2(s.crewPercent(crew) >= HabitRules.crewTarget ? c.good : c.warm, size: 20)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CrewBar(s.crewPercent(crew)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final id in crew.members.take(6))
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Avatar(s.person(id), size: 36, dot: _dot(context, s, s.person(id))),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    crew.chat.isEmpty
                        ? 'Say hello to your circle'
                        : '${crew.chat.last.from == s.meId ? 'You' : s.person(crew.chat.last.from).first}: ${crew.chat.last.deleted ? 'message deleted' : crew.chat.last.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(c.muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static Color? _dot(BuildContext context, AppState s, Person p) =>
      s.visitedOn(p, s.today) || s.intentOf(p, s.today).$1 == Going.coming ? context.c.good : null;
}

class CrewBar extends StatelessWidget {
  final int percent;
  const CrewBar(this.percent, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: '$percent percent of planned visits done, target ${HabitRules.crewTarget}',
      child: LayoutBuilder(
        builder: (_, box) => SizedBox(
          height: 14,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(4)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                height: 8,
                width: box.maxWidth * percent.clamp(0, 100) / 100,
                decoration: BoxDecoration(
                  gradient: percent >= HabitRules.crewTarget ? limeGradient : const LinearGradient(colors: [Color(0xFFFFD48A), ember]),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Positioned(
                left: box.maxWidth * HabitRules.crewTarget / 100,
                child: Container(width: 2, height: 14, color: c.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One person's plan for a day, with a one-tap way to join them.
class PlanLine extends StatelessWidget {
  final Person p;
  final DateTime day;
  const PlanLine(this.p, this.day, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final (going, time) = s.intentOf(p, day);
    final here = day == s.today && s.visitedOn(p, day);
    final mine = s.intentOf(s.me, day);
    final canJoin =
        p.id != s.meId &&
        !here &&
        going == Going.coming &&
        !s.timePassed(day, time) &&
        mine != (Going.coming, time) &&
        !(day == s.today && s.visitedOn(s.me, day));
    final (text, fg) = here
        ? (s.inNow(p) ? 'At the gym now' : 'Trained today', c.good)
        : switch (going) {
            Going.coming => (time.isEmpty ? 'Coming' : 'Coming at $time', c.good),
            Going.rest => ('Rest day, on plan', c.muted),
            Going.none => ('No plan yet', c.muted),
          };
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      child: Row(
        children: [
          Avatar(p, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(p.id == s.meId ? 'You' : p.first, style: T.title(c.ink)),
                    MiniBadges(p),
                  ],
                ),
                Text(text, style: T.title(fg, size: 13)),
              ],
            ),
          ),
          if (day == s.today && s.nudged(p))
            Text('Asked', style: T.title(c.muted, size: 13))
          else if (day == s.today && s.canNudge(p))
            AppButton(
              'Ask',
              small: true,
              kind: Btn.outline,
              icon: Icons.waving_hand_outlined,
              onTap: () {
                buzz();
                s.nudge(p);
              },
            ),
          if (canJoin)
            AppButton(
              'Join',
              small: true,
              kind: Btn.outline,
              onTap: () {
                buzz();
                s.setIntent(day, Going.coming, time);
                if (!s.locked) s.say('You and ${p.first}${time.isEmpty ? '' : ' at $time'}');
              },
            ),
        ],
      ),
    );
  }
}

class MyPlan extends StatelessWidget {
  final DateTime day;
  const MyPlan({super.key, required this.day});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.visitedOn(s.me, day)) return Text('You have trained. Your buddies can see it.', style: T.title(c.good));
    final (going, time) = s.intentOf(s.me, day);
    return Row(
      children: [
        Expanded(
          child: AppButton(
            going == Going.coming && time.isNotEmpty ? 'Coming $time' : "I'm coming",
            small: true,
            expand: true,
            kind: going == Going.coming ? Btn.dark : Btn.outline,
            icon: going == Going.coming ? Icons.check_rounded : null,
            onTap: () => pickTime(context, day),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppButton(
            'Rest day',
            small: true,
            expand: true,
            kind: going == Going.rest ? Btn.dark : Btn.outline,
            icon: going == Going.rest ? Icons.check_rounded : null,
            onTap: () => s.setIntent(day, going == Going.rest ? Going.none : Going.rest),
          ),
        ),
      ],
    );
  }
}

/// Lets you pick when you are coming on [day] on scroll wheels:
/// hour, minute and AM/PM. No keyboard and no clock face.
void pickTime(BuildContext context, DateTime day) {
  final s = context.read<AppState>();
  final now = s.intentOf(s.me, day);
  sheet(
    context,
    'What time?',
    (ctx) => TimeWheel(
      initial: now.$1 == Going.coming && now.$2.isNotEmpty ? now.$2 : s.myTime,
      passed: (t) => s.timePassed(day, t),
      onSet: (t) {
        s.setIntent(day, Going.coming, t);
        Navigator.pop(ctx);
      },
      onClear: now.$1 == Going.coming
          ? () {
              s.setIntent(day, Going.none);
              Navigator.pop(ctx);
            }
          : null,
    ),
  );
}

class TimeWheel extends StatefulWidget {
  final String initial;
  final bool Function(String) passed;
  final ValueChanged<String> onSet;
  final VoidCallback? onClear;
  const TimeWheel({super.key, required this.initial, required this.passed, required this.onSet, this.onClear});
  @override
  State<TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<TimeWheel> {
  static const _item = 48.0;
  late int _h, _m, _pm; // hour 1-12, minute step 0-11 (5 min each), 0 AM / 1 PM
  late final FixedExtentScrollController _hc, _mc, _ac;

  @override
  void initState() {
    super.initState();
    final total = minutesOf(widget.initial.isEmpty ? '6:00 PM' : widget.initial);
    final h24 = total ~/ 60;
    _h = h24 % 12 == 0 ? 12 : h24 % 12;
    _m = ((total % 60) / 5).round() % 12;
    _pm = h24 >= 12 ? 1 : 0;
    // Looping wheels start far from either end.
    _hc = FixedExtentScrollController(initialItem: 1200 + _h - 1);
    _mc = FixedExtentScrollController(initialItem: 1200 + _m);
    _ac = FixedExtentScrollController(initialItem: _pm);
  }

  @override
  void dispose() {
    _hc.dispose();
    _mc.dispose();
    _ac.dispose();
    super.dispose();
  }

  String get _text => '$_h:${(_m * 5).toString().padLeft(2, '0')} ${_pm == 1 ? 'PM' : 'AM'}';

  Widget _wheel(FixedExtentScrollController ctl, List<String> items, ValueChanged<int> on, {bool loop = true, required String label, double width = 76}) {
    final c = context.c;
    Widget cell(int i) => Center(child: Text(items[i], style: T.number(c.ink, size: 30)));
    return Semantics(
      label: label,
      child: SizedBox(
        width: width,
        child: ListWheelScrollView.useDelegate(
          controller: ctl,
          itemExtent: _item,
          diameterRatio: 1.6,
          perspective: 0.004,
          overAndUnderCenterOpacity: 0.35,
          physics: const FixedExtentScrollPhysics(),
          onSelectedItemChanged: (i) {
            HapticFeedback.selectionClick();
            setState(() => on(i % items.length));
          },
          childDelegate: loop
              ? ListWheelChildLoopingListDelegate(children: [for (var i = 0; i < items.length; i++) cell(i)])
              : ListWheelChildListDelegate(children: [for (var i = 0; i < items.length; i++) cell(i)]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final gone = widget.passed(_text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _item * 5,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: _item,
                decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.l)),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _wheel(_hc, [for (var h = 1; h <= 12; h++) '$h'], (i) => _h = i + 1, label: 'Hour'),
                  Text(':', style: T.number(c.ink, size: 30)),
                  _wheel(_mc, [for (var m = 0; m < 60; m += 5) m.toString().padLeft(2, '0')], (i) => _m = i, label: 'Minute'),
                  const SizedBox(width: 12),
                  _wheel(_ac, const ['AM', 'PM'], (i) => _pm = i, loop: false, label: 'AM or PM', width: 84),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 20,
          child: Center(child: gone ? Text('That time has passed today', style: T.body(c.bad, size: 13)) : null),
        ),
        const SizedBox(height: 8),
        AppButton('Coming at $_text', expand: true, onTap: gone ? null : () => widget.onSet(_text)),
        if (widget.onClear != null) ...[const SizedBox(height: 10), AppButton('Clear my plan', kind: Btn.outline, small: true, onTap: widget.onClear)],
      ],
    );
  }
}

class CrewPage extends StatefulWidget {
  final Crew crew;
  const CrewPage(this.crew, {super.key});
  @override
  State<CrewPage> createState() => _CrewPageState();
}

class _CrewPageState extends State<CrewPage> {
  final _text = TextEditingController();
  final _list = ScrollController();

  @override
  void dispose() {
    _text.dispose();
    _list.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppState>().markSeen(widget.crew);
    });
  }

  /// How long messages last in a trainer chat: 30 days, 90 days or a year.
  void _keep(BuildContext context) {
    sheet(
      context,
      'Disappearing messages',
      (ctx) => Consumer<AppState>(
        builder: (ctx, s, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Messages are deleted from both phones after this time', style: T.body(ctx.c.muted, size: 13)),
            const SizedBox(height: 8),
            for (final d in AppState.keepChoices)
              Line(
                lead: IconTile(Icons.timer_outlined),
                title: AppState.keepText(d),
                trail: Icon(
                  widget.crew.keepDays == d ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: widget.crew.keepDays == d ? ctx.c.good : ctx.c.muted,
                ),
                onTap: () {
                  s.setKeep(widget.crew, d);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _toEnd({bool jump = false}) {
    if (!_list.hasClients) return;
    // The list is reversed: offset 0 is the newest message.
    jump ? _list.jumpTo(0) : _list.animateTo(0, duration: M.base, curve: Curves.easeOut);
  }

  void _send(AppState s) {
    s.send(widget.crew, _text.text);
    if (!s.locked) _text.clear();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
  }

  /// Who is in the crew and their plan for today, on request.
  void _members(BuildContext context) => sheet(
    context,
    widget.crew.name,
    (ctx) => Consumer<AppState>(
      builder: (ctx, s, _) {
        final percent = s.crewPercent(widget.crew);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('$percent%', style: T.number(ctx.c.ink, size: 32)),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text('this week', style: T.body(ctx.c.muted, size: 13)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            CrewBar(percent),
            const SizedBox(height: 12),
            for (final p in widget.crew.members.map(s.person)) PlanLine(p, s.today),
            if (widget.crew.invited.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Waiting for approval', style: T.title(ctx.c.muted, size: 13)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final id in widget.crew.invited)
                    Chip(
                      label: Text(s.person(id).first, style: T.title(ctx.c.ink, size: 13)),
                      backgroundColor: ctx.c.surface,
                      side: BorderSide(color: ctx.c.line),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            MyPlan(day: s.today),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final crew = widget.crew;
    final at = RegExp(r'@(\w*)$').firstMatch(_text.text);
    final people = crew.members.map(s.person).toList();
    final mentions = at == null ? <Person>[] : people.where((p) => p.id != s.meId && p.first.toLowerCase().startsWith(at[1]!.toLowerCase())).toList();
    final percent = s.crewPercent(crew);
    final other = crew.direct ? s.otherIn(crew) : null;
    final trainerPair = other != null && AppState.isTrainerPair(s.me, other);
    if (s.unseen(crew) || s.notReadYet(crew)) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? s.markSeen(crew) : null);
    return SubPage(
      title: other?.name ?? crew.name,
      subtitle: other != null
          ? (trainerPair ? (other.isTrainer ? 'Your trainer' : 'Your client') : 'Gym buddy')
          : '${crew.members.length} members${crew.invited.isEmpty ? '' : ' · ${crew.invited.length} pending'} · $percent% this week',
      onTitle: other != null ? null : () => _members(context),
      onTitleLong: other != null && !trainerPair ? () => _buddyMenu(context, s, other) : null,
      pinned: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: sq(color: c.surface, borderRadius: BorderRadius.circular(R.m)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.timer_outlined, size: 14, color: c.muted),
                const SizedBox(width: 6),
                Text(
                  other != null
                      ? 'Messages disappear after ${AppState.keepText(crew.keepDays)}'
                      : 'Messages disappear in 24h',
                  style: T.body(c.muted, size: 12),
                ),
              ],
            ),
          ),
          if (crew.chat.any((m) => m.pinned)) ...[
            const SizedBox(height: 8),
            _PinnedStrip(crew),
          ],
          if (other == null) ...[
            const SizedBox(height: 8),
            _StickyCircleRsvp(crew: crew),
          ],
        ],
      ),
      actions: [
        if (other == null && context.watch<AppState>().madeCrew(crew))
          RoundIcon(Icons.add_a_photo_outlined, tip: 'Circle picture & name', onTap: () => editCrewSheet(context, crew)),
        if (other == null && crew.members.length + crew.invited.length < 6)
          RoundIcon(Icons.person_add_outlined, tip: 'Invite to circle', onTap: () => inviteCircleSheet(context, crew)),
        if (other != null)
          Semantics(
            button: true,
            label: 'Messages disappear after ${AppState.keepText(crew.keepDays)}. Change',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(R.full),
              onTap: () => _keep(context),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.full)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timer_outlined, size: 18, color: c.ink),
                    const SizedBox(width: 6),
                    Text(AppState.keepText(crew.keepDays), style: T.title(c.ink, size: 13)),
                  ],
                ),
              ),
            ),
          ),
      ],
      controller: _list,
      reverse: true,
      side: 28,
      footer: !s.chatOpen(crew)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                crew.id.contains('|')
                    ? 'Accept each other as gym buddies on the Gym buddies page to message.'
                    : '${other?.first ?? 'They'} ${other?.isTrainer == true ? 'is no longer your trainer' : 'is no longer your client'}. This chat is closed.',
                textAlign: TextAlign.center,
                style: T.body(c.muted, size: 13),
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (mentions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final p in mentions)
                            Choice(
                              '@${p.first}',
                              on: false,
                              onTap: () {
                                final t = '${_text.text.substring(0, at!.start)}@${p.first} ';
                                _text.value = TextEditingValue(
                                  text: t,
                                  selection: TextSelection.collapsed(offset: t.length),
                                );
                                setState(() {});
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        textCapitalization: TextCapitalization.sentences,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.send,
                        onTap: () => Future.delayed(const Duration(milliseconds: 300), () => mounted ? _toEnd() : null),
                        decoration: InputDecoration(
                          hintText: 'Message',
                          filled: true,
                          fillColor: c.surface,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.full), borderSide: BorderSide.none),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.full), borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.full), borderSide: BorderSide(color: c.line)),
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _send(s),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Send',
                      style: IconButton.styleFrom(backgroundColor: accentFill, foregroundColor: Colors.white, fixedSize: const Size(50, 50)),
                      onPressed: () => _send(s),
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                  ],
                ),
              ],
            ),
      children: [
        if (crew.chat.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(child: Text('No messages yet', style: T.body(c.muted))),
          ),
        for (final (i, m) in crew.chat.indexed)
          if (!s.blocked.contains(m.from)) ...[
            if (i == 0 || !_sameDay(crew.chat[i - 1].at, m.at)) _DayChip(m.at),
            GestureDetector(
              onLongPress: m.deleted ? null : () => _flag(context, s, crew, m),
              child: _Bubble(
                m,
                crew: crew,
                first: i == 0 || crew.chat[i - 1].from != m.from || !_sameDay(crew.chat[i - 1].at, m.at),
                names: other == null,
              ),
            ),
          ],
      ],
    );
  }
}

/// Compact sticky RSVP pill card pinned at the top of Gym Circle chat.
class _StickyCircleRsvp extends StatelessWidget {
  final Crew crew;
  const _StickyCircleRsvp({required this.crew});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final members = crew.members.map(s.person).toList();
    final goingCount = members.where((p) => s.visitedOn(p, s.today) || s.intentOf(p, s.today).$1 == Going.coming).length;
    final (myGoing, _) = s.intentOf(s.me, s.today);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Choice('Going', on: myGoing == Going.coming, onTap: () => pickTime(context, s.today)),
                Choice('Maybe', on: myGoing == Going.none, onTap: () => s.setIntent(s.today, Going.none)),
                Choice("Can't make it", on: myGoing == Going.rest, onTap: () => s.setIntent(s.today, Going.rest)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tag('$goingCount going', bg: c.goodBg, fg: c.good),
        ],
      ),
    );
  }
}

/// A crewmate's shared badge: the medal, what it took, and cheers.
class _Milestone extends StatelessWidget {
  final Message m;
  final Crew crew;
  const _Milestone(this.m, this.crew);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final a = s.badgeOfMessage(m);
    final mine = m.from == s.meId, cheered = m.cheers.contains(s.meId);
    final who = mine ? 'You' : s.person(m.from).first;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Panel(
        color: c.goodBg,
        child: Row(
          children: [
            if (a != null) ...[Medal(a, size: 44), const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mine ? m.text.replaceFirst(s.person(m.from).first, 'You') : m.text, style: T.title(c.ink, size: 15)),
                  if (a != null) Text('${a.value} · ${a.what.toLowerCase()}', style: T.body(c.muted, size: 12)),
                  Text(
                    m.cheers.isEmpty ? clockText(m.at) : '${m.cheers.length} ${m.cheers.length == 1 ? 'cheer' : 'cheers'} · ${clockText(m.at)}',
                    style: T.body(c.muted, size: 12),
                  ),
                ],
              ),
            ),
            if (!mine)
              Semantics(
                label: cheered ? 'Take back your cheer for $who' : 'Cheer $who',
                child: IconButton(
                  onPressed: () => s.cheer(crew, m),
                  icon: Icon(cheered ? Icons.celebration_rounded : Icons.celebration_outlined, color: cheered ? c.good : c.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final Message m;
  final Crew crew;
  final bool first, names;
  const _Bubble(this.m, {required this.crew, this.first = true, this.names = false});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (m.badge.isNotEmpty) return _Milestone(m, crew);
    final mine = m.from == s.meId;
    if (m.deleted) {
      return Padding(
        padding: EdgeInsets.only(top: first ? 8 : 2),
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: EdgeInsets.only(left: mine ? 0 : 38),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(R.xl - 6)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.block_rounded, size: 14, color: c.muted),
                const SizedBox(width: 6),
                Text(mine ? 'You deleted this message' : 'This message was deleted', style: T.body(c.muted, size: 13).copyWith(fontStyle: FontStyle.italic)),
                const SizedBox(width: 8),
                Text(clockText(m.at), style: T.body(c.muted, size: 11)),
              ],
            ),
          ),
        ),
      );
    }
    final fg = mine ? onLime : c.ink;
    final r = const Radius.circular(R.xl - 6), tail = const Radius.circular(6);
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72),
      padding: const EdgeInsets.fromLTRB(13, 8, 11, 6),
      decoration: BoxDecoration(
        gradient: mine ? limeGradient : null,
        color: mine ? null : c.card,
        border: mine ? null : Border.all(color: c.line),
        borderRadius: BorderRadius.only(
          topLeft: r,
          topRight: r,
          bottomLeft: mine || !first ? r : tail,
          bottomRight: mine && first ? tail : r,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (names && first && !mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(s.person(m.from).first, style: T.title(c.good, size: 12)),
            ),
          Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 8,
        children: [
          Text.rich(
            TextSpan(
              children: [
                for (final w in m.text.splitMapJoin(RegExp(r'@\w+'), onMatch: (x) => '\u0000${x[0]}\u0000', onNonMatch: (x) => x).split('\u0000'))
                  TextSpan(text: w, style: w.startsWith('@') ? T.title(mine ? fg : c.good, size: 15) : T.body(fg, size: 15)),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (m.pinned) ...[Icon(Icons.push_pin_rounded, size: 11, color: fg.withValues(alpha: 0.6)), const SizedBox(width: 3)],
              Text(clockText(m.at), style: T.body(fg.withValues(alpha: 0.6), size: 11)),
              if (mine) ...[
                const SizedBox(width: 3),
                Semantics(
                  label: s.readByAll(crew, m) ? 'Read' : 'Sent',
                  child: Icon(
                    s.readByAll(crew, m) ? Icons.done_all_rounded : Icons.done_rounded,
                    size: 15,
                    color: s.readByAll(crew, m) ? const Color(0xFF1565C0) : fg.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: first ? 8 : 2),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[SizedBox(width: 30, child: first ? Avatar(s.person(m.from), size: 28) : null), const SizedBox(width: 8)],
          Flexible(child: Semantics(label: mine ? 'You' : s.person(m.from).first, child: bubble)),
        ],
      ),
    );
  }
}

class NewsCard extends StatelessWidget {
  final Announcement n;
  final Widget? footer;
  final VoidCallback? onTap;
  const NewsCard(this.n, {super.key, this.footer, this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(n.title, style: T.title(c.ink, size: 16.5))),
              if (n.pinned) Icon(Icons.push_pin_rounded, size: 18, color: c.accent, semanticLabel: 'Pinned'),
            ],
          ),
          const SizedBox(height: 4),
          Text(n.body, style: T.body(c.ink)),
          const SizedBox(height: 8),
          Text(agoText(n.at, s.now), style: T.body(c.muted, size: 13)),
          ?footer,
        ],
      ),
    );
  }
}

class NewsList extends StatelessWidget {
  const NewsList({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (s.myNews.isEmpty) return const Empty('Nothing new', 'Announcements from your gym appear here.');
    return Column(
      children: [for (final n in s.myNews) Padding(padding: const EdgeInsets.only(top: 12), child: NewsCard(n))],
    );
  }
}

class LeagueCard extends StatelessWidget {
  const LeagueCard({super.key});
  static const shown = 5;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (!s.inLeague) {
      return Panel(
        padding: const EdgeInsets.all(S.card),
        child: Row(
          children: [
            const IconTile(Icons.emoji_events_outlined),
            const SizedBox(width: S.gutter),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.leagueName(s.me), style: T.title(c.ink, size: 16)),
                  Text('Ranked on level points', style: T.label(c.muted, size: 12)),
                ],
              ),
            ),
            AppButton('Join', small: true, onTap: () => s.setLeague(true)),
          ],
        ),
      );
    }
    final rows = s.leagueRows(s.me);
    final league = s.leagueName(s.me);
    final best = rows.isEmpty || rows.first.$2 <= 0 ? 1 : rows.first.$2;
    int rank(int score) => 1 + rows.where((r) => r.$2 > score).length;
    final top = rows.take(LeagueCard.shown).toList();
    final mine = rows.where((r) => r.$1.id == s.meId).firstOrNull;
    final myRank = mine == null ? null : rank(mine.$2);

    Widget row((Person, int) r) {
      final isMe = r.$1.id == s.meId;
      final rk = rank(r.$2);
      final leader = rk == 1;
      final pct = (r.$2 / best).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          decoration: sq(color: isMe ? c.goodBg : c.surface, borderRadius: BorderRadius.circular(R.m)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: leader
                    ? Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: c.good, shape: BoxShape.circle),
                        child: Text('1', style: T.label(cream, size: 12)),
                      )
                    : Text('$rk', style: T.title(isMe ? c.good : c.muted, size: 14)),
              ),
              const SizedBox(width: 8),
              Avatar(r.$1, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMe ? 'You' : r.$1.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.title(c.ink, size: 16),
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 4,
                        backgroundColor: c.card,
                        color: isMe || leader ? c.good : c.ink.withValues(alpha: 0.25),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text('${r.$2} pts', style: T.title(isMe || leader ? c.good : c.ink, size: 14)),
            ],
          ),
        ),
      );
    }

    return Panel(
      padding: const EdgeInsets.all(S.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: c.goodBg, borderRadius: BorderRadius.circular(R.m)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.emoji_events_rounded, size: 14, color: c.good),
                          const SizedBox(width: 4),
                          Text(league, style: T.label(c.good, size: 12)),
                        ],
                      ),
                    ),
                    if (myRank != null) Text('#$myRank of ${rows.length}', style: T.title(c.ink, size: 16)),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: 'Leave the league',
                excludeSemantics: true,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => s.setLeague(false),
                  child: Text('Leave', style: T.label(c.muted, size: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final r in top) row(r),
          if (mine != null && !top.contains(mine)) ...[
            Divider(height: 12, color: c.line),
            row(mine),
          ],
          if (rows.length > LeagueCard.shown) ...[
            const SizedBox(height: 4),
            InkWell(
              borderRadius: BorderRadius.circular(R.m),
              onTap: () => sheet(
                context,
                '$league, ${rows.length}',
                (ctx) => Column(children: [for (final r in rows) row(r)]),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('View all ${rows.length}', style: T.title(c.good, size: 14)),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 16, color: c.good),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens the private chat with a trainer or client.
void openChat(BuildContext context, Person other) {
  final c = context.read<AppState>().chatWith(other);
  if (c != null) push(context, CrewPage(c));
}

/// Long-press on a message: pin it; on someone else's, report or block too.
Future<void> _flag(BuildContext context, AppState s, Crew crew, Message m) async {
  final who = s.person(m.from);
  final mine = m.from == s.meId;
  final pick = await sheet<String>(
    context,
    mine ? 'Your message' : 'Message from ${who.first}',
    (ctx) => Column(
      children: [
        Line(
          lead: IconTile(m.pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
          title: m.pinned ? 'Unpin' : 'Pin & save',
          sub: m.pinned ? null : 'Kept up to 1 year',
          onTap: () => Navigator.pop(ctx, 'pin'),
          last: mine && !s.canDelete(m),
        ),
        if (s.canDelete(m))
          Line(
            lead: const IconTile(Icons.delete_outline_rounded),
            title: 'Delete for everyone',
            sub: 'Within 10 minutes of sending',
            onTap: () => Navigator.pop(ctx, 'delete'),
            last: true,
          ),
        if (!mine) ...[
          Line(
            lead: const IconTile(Icons.flag_outlined),
            title: 'Report to ${s.gym.name}',
            onTap: () => Navigator.pop(ctx, 'report'),
          ),
          Line(
            lead: const IconTile(Icons.block_rounded),
            title: 'Block ${who.first}',
            onTap: () => Navigator.pop(ctx, 'block'),
            last: true,
          ),
        ],
      ],
    ),
  );
  if (pick == 'pin') s.togglePin(crew, m);
  if (pick == 'delete') s.deleteForAll(crew, m);
  if (pick == 'report') s.report('message', AppState.messageKey(crew, m), m.from, m.text);
  if (pick == 'block') s.setBlocked(m.from, true);
}


bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Long-press on a buddy's name in their chat: profile or remove.
void _buddyMenu(BuildContext context, AppState s, Person p) => sheet(
  context,
  p.name,
  (ctx) => Column(
    children: [
      Line(
        lead: const IconTile(Icons.person_outline_rounded),
        title: 'Profile',
        onTap: () {
          Navigator.pop(ctx);
          personSheet(context, p);
        },
      ),
      if (s.isFriend(p))
        Line(
          lead: const IconTile(Icons.person_remove_outlined),
          title: 'Remove friend',
          last: true,
          onTap: () {
            s.unfriend(p);
            Navigator.pop(ctx);
            Navigator.pop(context);
          },
        ),
    ],
  ),
);

/// "Today" / "Yesterday" / a date, between days in a chat.
class _DayChip extends StatelessWidget {
  final DateTime at;
  const _DayChip(this.at);
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final w = CircleChatRow.when(at, s.now);
    final label = w.contains(':') ? 'Today' : w;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.full)),
          child: Text(label, style: T.label(c.muted, size: 11)),
        ),
      ),
    );
  }
}

/// Pinned messages, newest first; tap to see them all.
class _PinnedStrip extends StatelessWidget {
  final Crew crew;
  const _PinnedStrip(this.crew);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final pins = crew.chat.where((m) => m.pinned).toList().reversed.toList();
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: () => sheet(
        context,
        'Pinned · ${pins.length}',
        (ctx) => Column(
          children: [
            for (final (i, m) in pins.indexed)
              Line(
                lead: Avatar(s.person(m.from), size: 32),
                title: m.text,
                sub: '${m.from == s.meId ? 'You' : s.person(m.from).first} · ${CircleChatRow.when(m.at, s.now)}',
                last: i == pins.length - 1,
                trail: IconButton(
                  tooltip: 'Unpin',
                  onPressed: () {
                    s.togglePin(crew, m);
                    Navigator.pop(ctx);
                  },
                  icon: Icon(Icons.close_rounded, color: ctx.c.muted),
                ),
              ),
          ],
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.push_pin_rounded, size: 16, color: c.good),
          const SizedBox(width: 8),
          Expanded(child: Text(pins.first.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(c.ink, size: 13))),
          if (pins.length > 1) Tag('${pins.length}', bg: c.goodBg, fg: c.good),
        ],
      ),
    );
  }
}

/// A circle's picture, or its first letter. The person who made the circle
/// long-presses it to change the picture or rename the circle.
class CrewIcon extends StatelessWidget {
  final Crew crew;
  final double size;
  const CrewIcon(this.crew, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final mine = s.madeCrew(crew);
    final face = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.goodBg, shape: BoxShape.circle),
      child: crew.photo != null
          ? SizedBox.expand(child: LocalPhoto(crew.photo!))
          : Text(crew.name.isEmpty ? '?' : crew.name[0].toUpperCase(), style: T.title(c.good, size: size * 0.42)),
    );
    if (!mine) return face;
    return Tooltip(
      message: 'Hold to edit circle',
      child: GestureDetector(onLongPress: () => editCrewSheet(context, crew), child: face),
    );
  }
}

/// Change a circle's picture or name. Only for the person who made it.
void editCrewSheet(BuildContext context, Crew crew) {
  final s = context.read<AppState>();
  if (!s.madeCrew(crew)) return;
  sheet(
    context,
    crew.name,
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Line(
          lead: const IconTile(Icons.add_a_photo_outlined),
          title: 'Change picture',
          onTap: () async {
            Navigator.pop(ctx);
            final p = await pickPhoto(context, 'circles');
            if (p != null) s.setCrewPhoto(crew, p);
          },
        ),
        if (crew.photo != null)
          Line(
            lead: const IconTile(Icons.hide_image_outlined),
            title: 'Remove picture',
            onTap: () {
              Navigator.pop(ctx);
              s.setCrewPhoto(crew, null);
            },
          ),
        Line(
          lead: const IconTile(Icons.edit_outlined),
          title: 'Rename',
          last: true,
          onTap: () async {
            Navigator.pop(ctx);
            final ctl = TextEditingController(text: crew.name);
            final n = await showDialog<String>(
              context: context,
              builder: (d) => AlertDialog(
                title: const Text('Rename circle'),
                content: TextField(controller: ctl, autofocus: true, maxLength: 24, textCapitalization: TextCapitalization.words),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(d, ctl.text.trim()), child: const Text('Save')),
                ],
              ),
            );
            ctl.dispose();
            if (n != null && n.isNotEmpty) s.renameCrew(crew, n);
          },
        ),
      ],
    ),
  );
}
