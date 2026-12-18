import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/onboarding_fields.dart';
import '../state/app_state.dart';
import '../state/gym_draft.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'walkthrough.dart';
import 'photo.dart';

/// Renders any [FieldSpec] against a [GymDraft]. Screens never build fields by hand.
class FieldInput extends StatelessWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final bool showErrors;
  const FieldInput(this.spec, this.draft, {super.key, this.showErrors = false});

  @override
  Widget build(BuildContext context) {
    final err = showErrors ? draft.error(spec) : null;
    final label = spec.required ? '${spec.label} *' : spec.label;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: switch (spec.kind) {
        FieldKind.text || FieldKind.phone || FieldKind.email || FieldKind.url || FieldKind.money => _TextInput(spec, draft, label, err),
        FieldKind.photo || FieldKind.file => _PhotoInput(spec, draft, label, err),
        FieldKind.time => _TimeInput(spec, draft, label, err),
        FieldKind.days => _DaysInput(spec, draft, label, err),
        FieldKind.multi => spec.categories.isNotEmpty ? _CategorizedChipsInput(spec, draft, label, err) : _ChipsInput(spec, draft, label, err),
        FieldKind.plans => _PlansInput(draft, label, err),
      },
    );
  }
}

class _Labelled extends StatelessWidget {
  final String label;
  final String? error;
  final Widget? trail;
  final Widget child;
  const _Labelled(this.label, this.error, this.child, {this.trail});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: Text(label, style: T.label(context.c.muted))),
          ?trail,
        ],
      ),
      const SizedBox(height: 8),
      child,
      if (error != null)
        Builder(
          builder: (ctx) {
            walkRevealError(ctx);
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(error!, style: T.body(context.c.bad, size: 12)),
            );
          },
        ),
    ],
  );
}

class _TextInput extends StatefulWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final String label;
  final String? error;
  const _TextInput(this.spec, this.draft, this.label, this.error);
  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final ctl = TextEditingController(text: widget.draft[widget.spec.id]);
  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.spec.kind;
    return TextField(
      controller: ctl,
      keyboardType: switch (k) {
        FieldKind.phone => TextInputType.number,
        FieldKind.email => TextInputType.emailAddress,
        FieldKind.url => TextInputType.url,
        FieldKind.money => TextInputType.number,
        _ => TextInputType.text,
      },
      textCapitalization: k == FieldKind.text ? TextCapitalization.words : TextCapitalization.none,
      inputFormatters: switch (k) {
        FieldKind.phone => [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
        FieldKind.money => [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
        _ => null,
      },
      decoration: InputDecoration(labelText: widget.label, hintText: widget.spec.hint.isEmpty ? null : widget.spec.hint, errorText: widget.error),
      onChanged: (v) => widget.draft.setText(widget.spec.id, v),
    );
  }
}

class _PhotoInput extends StatelessWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final String label;
  final String? error;
  const _PhotoInput(this.spec, this.draft, this.label, this.error);
  @override
  Widget build(BuildContext context) {
    final path = draft[spec.id];
    return _Labelled(
      label,
      error,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (path.isNotEmpty) ...[PhotoPreview(path, title: spec.label), const SizedBox(height: 8)],
          AppButton(
            path.isEmpty ? 'Add photo' : 'Change photo',
            kind: Btn.outline,
            small: true,
            icon: Icons.add_a_photo_outlined,
            onTap: () async {
              final p = await pickPhoto(context, 'gym_setup');
              if (p != null) draft.setText(spec.id, p);
            },
          ),
        ],
      ),
    );
  }
}

class _TimeInput extends StatelessWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final String label;
  final String? error;
  const _TimeInput(this.spec, this.draft, this.label, this.error);
  @override
  Widget build(BuildContext context) {
    final v = draft[spec.id];
    return _Labelled(
      label,
      error,
      Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(R.m),
          onTap: () async {
            final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 6, minute: 0));
            if (t != null && context.mounted) draft.setText(spec.id, t.format(context));
          },
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: S.gutter),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(R.m),
              border: Border.all(color: context.c.line),
            ),
            child: Row(children: [
              Icon(Icons.schedule_rounded, size: 18, color: context.c.muted),
              const SizedBox(width: 8),
              Expanded(child: Text(v.isEmpty ? 'Set time' : v, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(context.c.ink))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DaysInput extends StatelessWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final String label;
  final String? error;
  const _DaysInput(this.spec, this.draft, this.label, this.error);

  bool _sameDays(List<String> a, List<String> b) => a.length == b.length && a.every(b.contains);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final picked = draft.picked(spec.id);
    final closed = [
      for (final d in weekdays)
        if (!picked.contains(d)) d,
    ];
    final summary = picked.isEmpty
        ? 'All closed'
        : closed.isEmpty
        ? 'Open all 7 days'
        : '${picked.length} open · Closed ${closed.join(', ')}';

    const presets = [
      ('All days', weekdays),
      ('Mon–Sat', ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']),
      ('Mon–Fri', ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']),
    ];

    Widget dayTile(String day) {
      final open = picked.contains(day);
      return Semantics(
        button: true,
        selected: open,
        label: '$day, ${open ? 'Open' : 'Closed'}',
        excludeSemantics: true,
        child: Material(
          color: open ? c.goodBg : c.control,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(R.m),
            side: BorderSide(color: open ? c.good : c.outline, width: open ? 1.8 : 1),
          ),
          child: InkWell(
            customBorder: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(R.m)),
            onTap: () {
              HapticFeedback.selectionClick();
              draft.toggle(spec.id, day);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(open ? Icons.check_circle_rounded : Icons.cancel_outlined, size: 18, color: open ? c.good : c.muted),
                  const SizedBox(height: 4),
                  Text(day, maxLines: 1, style: T.title(open ? c.good : c.ink, size: 13)),
                  const SizedBox(height: 2),
                  Text(open ? 'Open' : 'Closed', maxLines: 1, style: T.label(open ? c.good : c.muted, size: 10.5)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _Labelled(
      label,
      error,
      trail: Text(summary, style: T.label(picked.isEmpty ? c.bad : c.good, size: 11.5)),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (spec.hint.isNotEmpty) ...[
            Text(spec.hint, style: T.body(c.muted, size: 12.5)),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (name, days) in presets)
                Choice(name, on: _sameDays(picked, days), onTap: () => draft.setPicks(spec.id, days)),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final largeText = MediaQuery.textScalerOf(context).scale(10) > 12 || box.maxWidth < 330;
              if (largeText) {
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in weekdays) SizedBox(width: (box.maxWidth - 24) / 4, child: dayTile(d)),
                  ],
                );
              }
              return Row(
                children: [
                  for (final (i, d) in weekdays.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: dayTile(d)),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ChipsInput extends StatelessWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final String label;
  final String? error;
  const _ChipsInput(this.spec, this.draft, this.label, this.error);
  @override
  Widget build(BuildContext context) {
    final picked = draft.picked(spec.id);
    return _Labelled(
      label,
      error,
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in spec.options)
            Choice(o, on: picked.contains(o), checkmark: !singlePick.contains(spec.id), onTap: () => draft.toggle(spec.id, o)),
        ],
      ),
    );
  }
}

class _CategorizedChipsInput extends StatefulWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final String label;
  final String? error;
  const _CategorizedChipsInput(this.spec, this.draft, this.label, this.error);

  @override
  State<_CategorizedChipsInput> createState() => _CategorizedChipsInputState();
}

class _CategorizedChipsInputState extends State<_CategorizedChipsInput> {
  final _q = TextEditingController();
  final Set<String> _open = {};

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _toggleCategory(List<String> current, List<String> items, bool selectAll) {
    final next = [...current];
    if (selectAll) {
      for (final item in items) {
        if (!next.contains(item)) next.add(item);
      }
    } else {
      next.removeWhere(items.contains);
    }
    widget.draft.setPicks(widget.spec.id, next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final picked = widget.draft.picked(widget.spec.id);
    final q = _q.text.trim().toLowerCase();
    return _Labelled(
      widget.label,
      widget.error,
      trail: picked.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tag('${picked.length} selected', bg: c.goodBg, fg: c.good),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => widget.draft.setPicks(widget.spec.id, const []),
                  child: Text('Clear', style: T.label(c.muted, size: 12)),
                ),
              ],
            ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchBox(hint: 'Search ${widget.label.toLowerCase()}', controller: _q, onChanged: (_) => setState(() {})),
          const SizedBox(height: 10),
          for (final (i, cat) in widget.spec.categories.indexed)
            Builder(
              builder: (context) {
                final filtered = q.isEmpty ? cat.items : cat.items.where((x) => x.toLowerCase().contains(q)).toList();
                if (q.isNotEmpty && filtered.isEmpty) return const SizedBox.shrink();
                final count = cat.items.where(picked.contains).length;
                final all = count == cat.items.length;
                final expanded = q.isNotEmpty || _open.contains(cat.title);
                return Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                  child: Panel(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(R.s),
                          onTap: () => setState(() => expanded ? _open.remove(cat.title) : _open.add(cat.title)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  count > 0 ? '${cat.title} ($count)' : cat.title,
                                  style: T.title(count > 0 ? c.good : c.ink, size: 15),
                                ),
                              ),
                              Text('$count/${cat.items.length}', style: T.label(count > 0 ? c.good : c.muted, size: 12)),
                              const SizedBox(width: 6),
                              Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20, color: c.muted),
                            ],
                          ),
                        ),
                        if (expanded) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(R.s),
                              onTap: () => _toggleCategory(picked, cat.items, !all),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                child: Text(all ? 'Clear group' : 'Select all', style: T.title(c.accent, size: 12)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final item in filtered)
                                Choice(item, on: picked.contains(item), checkmark: true, onTap: () => widget.draft.toggle(widget.spec.id, item)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _PlansInput extends StatefulWidget {
  final GymDraft draft;
  final String label;
  final String? error;
  const _PlansInput(this.draft, this.label, this.error);
  @override
  State<_PlansInput> createState() => _PlansInputState();
}

class _PlansInputState extends State<_PlansInput> {
  static const _commonNames = ['Monthly', 'Quarterly', 'Half-yearly', 'Annual'];
  late final TextEditingController name, fee, perks;
  late int _seenSync;

  @override
  void initState() {
    super.initState();
    final (pn, pf, pp) = widget.draft.pending;
    name = TextEditingController(text: pn);
    fee = TextEditingController(text: pf > 0 ? '$pf' : '');
    perks = TextEditingController(text: pp);
    _seenSync = widget.draft.planSync;
    widget.draft.addListener(_onDraft);
  }

  void _onDraft() {
    if (!mounted || widget.draft.planSync == _seenSync) return;
    _seenSync = widget.draft.planSync;
    final (pn, pf, pp) = widget.draft.pending;
    name.text = pn;
    fee.text = pf > 0 ? '$pf' : '';
    perks.text = pp;
  }

  @override
  void dispose() {
    widget.draft.removeListener(_onDraft);
    name.dispose();
    fee.dispose();
    perks.dispose();
    super.dispose();
  }

  void _add() {
    final n = name.text.trim(), f = int.tryParse(fee.text) ?? 0;
    if (n.isEmpty || f <= 0) return;
    widget.draft.addPlan(n, f, perks.text.trim());
  }

  void _sync([String _ = '']) => widget.draft.setPending(name.text, int.tryParse(fee.text) ?? 0, perks.text);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ready = name.text.trim().isNotEmpty && (int.tryParse(fee.text) ?? 0) > 0;
    final suggestions = [
      for (final s in _commonNames)
        if (!widget.draft.plans.any((p) => p.$1.toLowerCase() == s.toLowerCase())) s,
    ];
    return _Labelled(
      widget.label,
      widget.error,
      trail: widget.draft.plans.isEmpty ? null : Tag('${widget.draft.plans.length} added', bg: c.goodBg, fg: c.good),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (n, f, p)) in widget.draft.plans.indexed)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(R.m),
                border: Border(left: BorderSide(color: c.accent, width: 3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n, style: T.title(c.ink, size: 15)),
                        Text(switch (widget.draft.planMonths[n] ?? 1) { 1 => '1 month', final m => '$m months' }, style: T.label(c.accent, size: 12)),
                        if (p.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(p.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).join(' · '),
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body(c.muted, size: 12)),
                        ],
                      ],
                    ),
                  ),
                  Text('₹${money(f)}', style: T.title(c.ink, size: 17)),
                  IconButton(
                    tooltip: 'Edit $n',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.edit_outlined, size: 18, color: c.muted),
                    onPressed: () => widget.draft.editPlan(i),
                  ),
                  IconButton(
                    tooltip: 'Remove $n',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 18, color: c.muted),
                    onPressed: () => widget.draft.removePlan(i),
                  ),
                ],
              ),
            ),
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Icon(Icons.add_card_outlined, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Flexible(child: Text(widget.draft.plans.isEmpty ? 'Create your first plan' : 'Add another plan', style: T.title(c.ink, size: 15), overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 12),
                if (suggestions.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in suggestions)
                        Choice(
                          s,
                          on: name.text.trim().toLowerCase() == s.toLowerCase(),
                          onTap: () {
                            name.text = s;
                            name.selection = TextSelection.collapsed(offset: s.length);
                            _sync();
                            widget.draft.setPendingMonths(switch (s) { 'Quarterly' => 3, 'Half-yearly' => 6, 'Annual' => 12, _ => 1 });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: name,
                        textCapitalization: TextCapitalization.words,
                        onChanged: _sync,
                        decoration: const InputDecoration(labelText: 'Plan name *', hintText: 'Monthly'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: fee,
                        onChanged: _sync,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                        style: T.title(c.ink, size: 20),
                        decoration: const InputDecoration(labelText: 'Fee *', prefixText: '₹ ', hintText: '1500'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // How long one payment covers, as in the owner's plan editor.
                Text('Covers', style: T.body(c.muted, size: 13)),
                const SizedBox(height: 6),
                ChoiceRow<int>(
                  options: const [(1, '1 month'), (3, '3 months'), (6, '6 months'), (12, '12 months')],
                  value: widget.draft.pendingMonths,
                  onChanged: widget.draft.setPendingMonths,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: perks,
                  onChanged: _sync,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: "What's included (one per line)",
                    hintText: 'Full gym access\nLocker\nOne PT session',
                  ),
                ),
                const SizedBox(height: 12),
                AppButton(
                  'Add plan',
                  kind: Btn.primary,
                  icon: Icons.add_rounded,
                  expand: true,
                  onTap: () {
                    if (ready) return _add();
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(const SnackBar(content: Text('Enter a plan name and fee')));
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
