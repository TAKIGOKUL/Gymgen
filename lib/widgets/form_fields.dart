import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/onboarding_fields.dart';
import '../state/gym_draft.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'photo.dart';

const accentColors = {
  'Lime': Color(0xFFC6F432),
  'Orange': Color(0xFFFF8A3D),
  'Blue': Color(0xFF4C8DFF),
  'Pink': Color(0xFFFF5FA2),
  'Purple': Color(0xFF9B6BFF),
  'Teal': Color(0xFF2EC4B6),
};

/// Renders any [FieldSpec] against a [GymDraft]. Screens never build fields by hand.
class FieldInput extends StatelessWidget {
  final FieldSpec spec;
  final GymDraft draft;
  final bool showErrors;
  const FieldInput(this.spec, this.draft, {super.key, this.showErrors = false});

  @override
  Widget build(BuildContext context) {
    final err = showErrors ? draft.error(spec) : null;
    final label = spec.required ? spec.label : '${spec.label} (optional)';
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: switch (spec.kind) {
        FieldKind.text || FieldKind.phone || FieldKind.email || FieldKind.url || FieldKind.money => _TextInput(spec, draft, label, err),
        FieldKind.photo || FieldKind.file => _PhotoInput(spec, draft, label, err),
        FieldKind.time => _TimeInput(spec, draft, label, err),
        FieldKind.days || FieldKind.multi || FieldKind.color => _ChipsInput(spec, draft, label, err),
        FieldKind.plans => _PlansInput(draft, label, err),
      },
    );
  }
}

class _Labelled extends StatelessWidget {
  final String label;
  final String? error;
  final Widget child;
  const _Labelled(this.label, this.error, this.child);
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: T.label(context.c.muted)),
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
            spec.kind == FieldKind.color
                ? _Swatch(o, accentColors[o] ?? context.c.accent, picked.contains(o), () => draft.toggle(spec.id, o))
                : Choice(o, on: picked.contains(o), onTap: () => draft.toggle(spec.id, o)),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final String name;
  final Color color;
  final bool on;
  final VoidCallback onTap;
  const _Swatch(this.name, this.color, this.on, this.onTap);
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: name,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: on ? context.c.ink : Colors.transparent, width: 3),
        ),
        child: on ? const Icon(Icons.check_rounded, color: Colors.black) : null,
      ),
    ),
  );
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
  final name = TextEditingController(), fee = TextEditingController(), perks = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    fee.dispose();
    perks.dispose();
    super.dispose();
  }

  void _add() {
    final n = name.text.trim(), f = int.tryParse(fee.text) ?? 0;
    if (n.isEmpty || f <= 0) return;
    widget.draft.addPlan(n, f, perks.text.trim());
    name.clear();
    fee.clear();
    perks.clear();
  }

  void _sync(String _) => widget.draft.setPending(name.text, int.tryParse(fee.text) ?? 0, perks.text.trim());

  @override
  Widget build(BuildContext context) => _Labelled(
    widget.label,
    widget.error,
    Column(
      children: [
        for (final (i, (n, f, p)) in widget.draft.plans.indexed)
          Line(
            title: n,
            sub: ['₹$f', ...p.split('\n').where((l) => l.trim().isNotEmpty).map((l) => '• ${l.trim()}')].join('\n'),
            trail: IconButton(tooltip: 'Remove $n', icon: const Icon(Icons.close_rounded), onPressed: () => widget.draft.removePlan(i)),
          ),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: name,
                onChanged: _sync,
                decoration: const InputDecoration(labelText: 'Plan name', hintText: 'Monthly'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TextField(
                controller: fee,
                onChanged: _sync,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Fee ₹'),
              ),
            ),
            IconButton(tooltip: 'Add plan', icon: const Icon(Icons.add_circle_rounded), onPressed: _add),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: perks,
          onChanged: _sync,
          minLines: 2,
          maxLines: 6,
          decoration: const InputDecoration(labelText: "What's included (one per line)", hintText: 'Full gym access\nLocker\nOne PT session'),
        ),
      ],
    ),
  );
}
