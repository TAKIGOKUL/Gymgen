import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/onboarding_fields.dart';
import '../state/app_state.dart';
import '../state/gym_draft.dart';
import '../theme/app_theme.dart';
import 'common.dart';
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
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(error!, style: T.body(context.c.bad, size: 12)),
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
        FieldKind.phone => TextInputType.phone,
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
      AppButton(
        v.isEmpty ? 'Set time' : v,
        kind: Btn.outline,
        small: true,
        icon: Icons.schedule_rounded,
        onTap: () async {
          final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 6, minute: 0));
          if (t != null && context.mounted) draft.setText(spec.id, t.format(context));
        },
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

class _CategorizedChipsInput extends StatelessWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final String label;
  final String? error;
  const _CategorizedChipsInput(this.spec, this.draft, this.label, this.error);

  void _toggleCategory(List<String> current, List<String> items, bool selectAll) {
    final next = [...current];
    if (selectAll) {
      for (final item in items) {
        if (!next.contains(item)) next.add(item);
      }
    } else {
      next.removeWhere(items.contains);
    }
    draft.setPicks(spec.id, next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final picked = draft.picked(spec.id);
    return _Labelled(
      label,
      error,
      trail: picked.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tag('${picked.length} selected', bg: c.goodBg, fg: c.good),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => draft.setPicks(spec.id, const []),
                  child: Text('Clear', style: T.label(c.muted, size: 12)),
                ),
              ],
            ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, cat) in spec.categories.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final count = cat.items.where(picked.contains).length;
                final all = count == cat.items.length;
                return Panel(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(cat.title, style: T.title(c.ink, size: 15))),
                          Text('$count/${cat.items.length}', style: T.label(count > 0 ? c.good : c.muted, size: 12)),
                          const SizedBox(width: 10),
                          InkWell(
                            borderRadius: BorderRadius.circular(R.s),
                            onTap: () => _toggleCategory(picked, cat.items, !all),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              child: Text(all ? 'None' : 'All', style: T.title(c.accent, size: 12)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in cat.items)
                            Choice(item, on: picked.contains(item), checkmark: true, onTap: () => draft.toggle(spec.id, item)),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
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
  static const _commonNames = ['Monthly', 'Quarterly', 'Half-yearly', 'Yearly'];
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
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(child: Text(n, style: T.title(c.ink, size: 15))),
                              const SizedBox(width: 8),
                              Tag('₹${money(f)}', bg: c.goodBg, fg: c.good),
                            ],
                          ),
                          if (p.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            for (final line in p.split('\n').where((l) => l.trim().isNotEmpty))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Text('• ${line.trim()}', style: T.body(c.muted, size: 13)),
                              ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit $n',
                      icon: Icon(Icons.edit_outlined, size: 20, color: c.muted),
                      onPressed: () => widget.draft.editPlan(i),
                    ),
                    IconButton(
                      tooltip: 'Remove $n',
                      icon: Icon(Icons.close_rounded, size: 20, color: c.muted),
                      onPressed: () => widget.draft.removePlan(i),
                    ),
                  ],
                ),
              ),
            ),
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                        decoration: const InputDecoration(labelText: 'Fee ₹ *', hintText: '1500'),
                      ),
                    ),
                  ],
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
                  widget.draft.plans.isEmpty ? 'Save plan' : 'Add another plan',
                  small: true,
                  kind: ready ? Btn.primary : Btn.outline,
                  icon: Icons.add_rounded,
                  expand: true,
                  onTap: ready ? _add : null,
                ),
                const SizedBox(height: 6),
                Text(
                  'Features entered above are saved with this plan automatically when you continue.',
                  style: T.body(c.muted, size: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
