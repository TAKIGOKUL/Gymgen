import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/share.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Paying the gym: open a UPI app with everything filled in, then send the
/// UPI reference so the gym can match it in their bank app. Nothing counts
/// as paid until the gym confirms it.
void paySheet(BuildContext context) => sheet(context, 'Pay your gym', (_) => const _PayBody());

class _PayBody extends StatefulWidget {
  const _PayBody();
  @override
  State<_PayBody> createState() => _PayBodyState();
}

class _PayBodyState extends State<_PayBody> {
  final _ref = TextEditingController();

  @override
  void dispose() {
    _ref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, g = s.gymOf(me), fee = s.amountDue(me);
    if (!g.verified) {
      return Panel(
        color: c.warmBg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tag('Pending verification', bg: c.card, fg: c.warm),
            const SizedBox(height: 8),
            Text('Live online payments are paused', style: T.title(c.ink)),
            const SizedBox(height: 4),
            Text(
              '${g.name} is still completing ownership verification. Pay at the front desk for now.',
              style: T.body(c.muted, size: 13),
            ),
          ],
        ),
      );
    }
    final waiting = s.myClaim;
    final last = s.lastClaimOf(me);
    final ok = AppState.validRef(_ref.text);
    Widget step(int n, String title, Widget body) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.goodBg, shape: BoxShape.circle),
            child: Text('$n', style: T.title(c.good, size: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: T.title(c.ink, size: 15)),
                const SizedBox(height: 8),
                body,
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          color: c.surface,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${me.plan} · ${g.name}', style: T.body(c.muted, size: 13)),
                    const SizedBox(height: 2),
                    Text('₹${money(fee)}', style: T.h1(c.ink, size: 28)),
                  ],
                ),
              ),
              if (s.overdue(me)) Tag(s.lapsed(me) ? 'Lapsed' : '${s.gymOf(me).grace + s.dueIn(me)} days of grace left', bg: s.lapsed(me) ? c.badBg : c.warmBg),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (waiting != null)
          Panel(
            child: Row(
              children: [
                Icon(Icons.hourglass_top_rounded, color: c.warm),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Waiting for ${g.name} to confirm', style: T.title(c.ink)),
                      Text('₹${money(waiting.amount)} · UPI ref ${waiting.ref}', style: T.body(c.muted, size: 13)),
                    ],
                  ),
                ),
              ],
            ),
          )
        else ...[
          if (last?.state == ClaimState.rejected)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                '${g.name} could not find UPI ref ${last!.ref}. Check the number in your UPI app, or pay at the desk.',
                style: T.body(c.bad, size: 13),
              ),
            ),
          step(
            1,
            'Pay ₹${money(fee)} in your UPI app',
            AppButton(
              'Open UPI app',
              icon: Icons.open_in_new_rounded,
              lead: true,
              expand: true,
              onTap: g.upi.isEmpty
                  ? null
                  : () async {
                      if (!await Outside.upi(g, fee, '${me.plan} fee, ${me.name}')) s.say('No UPI app found. Pay ${g.upi} from any UPI app');
                    },
            ),
          ),
          step(
            2,
            'Type the 12-digit UPI reference',
            TextField(
              controller: _ref,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'UTR, in your UPI app’s receipt',
                helperText: 'Paid to ${g.upi.isEmpty ? 'the gym' : g.upi}',
                errorText: _ref.text.isEmpty || ok ? null : '12 digits',
              ),
            ),
          ),
          AppButton(
            'Send to ${g.name} to confirm',
            expand: true,
            onTap: ok
                ? () {
                    s.claimPaid(_ref.text);
                    Navigator.pop(context);
                  }
                : null,
          ),
          const SizedBox(height: 10),
          Text(
            'Your fee counts as paid once the gym sees the money arrive. Cash? Pay at the desk.',
            textAlign: TextAlign.center,
            style: T.body(c.muted, size: 12),
          ),
        ],
      ],
    );
  }
}

/// Every payment you made, each with an invoice to share.
class MyPayments extends StatelessWidget {
  final Person? who;
  const MyPayments({super.key, this.who});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final p = who ?? s.me;
    final list = s.payments.where((x) => x.personId == p.id).toList()..sort((a, b) => b.at.compareTo(a.at));
    return SubPage(
      title: 'Payments',
      subtitle: who == null ? null : p.name,
      children: [
        const SizedBox(height: 8),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(child: Text('No payments yet', style: T.body(c.muted))),
          ),
        for (final x in list) Padding(padding: const EdgeInsets.only(bottom: 10), child: PaymentRow(x)),
      ],
    );
  }
}

class PaymentRow extends StatelessWidget {
  final Payment x;
  final bool showName;
  const PaymentRow(this.x, {super.key, this.showName = false});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final who = s.person(x.personId);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('₹${money(x.amount)}${showName ? ' · ${who.name}' : ''}', style: T.title(c.ink, size: 16)),
                Text(
                  '${dateText(x.at)} · ${x.method}${x.ref.isEmpty ? '' : ' · ${x.ref}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(c.muted, size: 13),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              final f = await Outside.invoice(s.gymOf(who), who, x);
              await Outside.shareFile(f, text: 'Invoice from ${s.gymOf(who).name}');
            },
            icon: Icon(Icons.ios_share_rounded, size: 18, color: c.good),
            label: Text('Invoice', style: T.title(c.good, size: 14)),
          ),
        ],
      ),
    );
  }
}
