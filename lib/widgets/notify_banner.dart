import 'package:flutter/material.dart';

import '../services/push.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Asks for Android's notification permission so reminders can arrive.
/// Hidden once notifications are allowed; rechecks when the app returns
/// from Android settings.
class NotifyBanner extends StatefulWidget {
  const NotifyBanner({super.key});
  @override
  State<NotifyBanner> createState() => _NotifyBannerState();
}

class _NotifyBannerState extends State<NotifyBanner> with WidgetsBindingObserver {
  bool _on = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final on = await Push.enabled();
    if (mounted && on != _on) setState(() => _on = on);
  }

  @override
  Widget build(BuildContext context) {
    if (_on) return const SizedBox.shrink();
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        color: c.warmBg,
        child: Row(
          children: [
            Icon(Icons.notifications_off_outlined, color: c.warm),
            const SizedBox(width: 12),
            Expanded(child: Text('Reminders are off', style: T.title(c.ink, size: 15))),
            AppButton(
              'Turn on',
              small: true,
              onTap: () async {
                final ok = await Push.ask();
                if (mounted) setState(() => _on = ok);
              },
            ),
          ],
        ),
      ),
    );
  }
}
