import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../api/api_client.dart';
import '../../api/desk_service.dart';
import '../../logic/desk_code.dart';
import '../../platform/system.dart';
import '../../state/app_state.dart';

/// Locked front-desk screen for a gym's phone or tablet: shows the check-in
/// QR (6-hour code), keeps the screen on, pins the app, and needs the desk
/// password to leave. Money and members are never reachable from here.
class DeskModePage extends StatefulWidget {
  const DeskModePage({super.key, this.service});
  final DeskService? service;

  @override
  State<DeskModePage> createState() => _DeskModePageState();
}

class _DeskModePageState extends State<DeskModePage> {
  late final DeskService desk = widget.service ?? DeskService(ApiClient());
  final _code = TextEditingController(), _pw = TextEditingController();
  String? _err;
  bool _busy = false;
  Timer? _tick;

  bool get _server => desk.api.configured;

  @override
  void initState() {
    super.initState();
    desk.addListener(_changed);
    if (_server) {
      desk.restore().then((_) => desk.locked ? _lock() : null);
    } else {
      _lock();
    }
  }

  void _changed() => mounted ? setState(() {}) : null;

  Future<void> _lock() async {
    await WakelockPlus.enable();
    await System.pin(true);
    // Re-ask the server a minute after the code lapses; same code until then.
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      final u = desk.codeUntil;
      if (_server && (u == null || DateTime.now().toUtc().isAfter(u))) desk.refresh();
      _changed();
    });
    _changed();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    final e = await desk.signIn(_code.text, _pw.text);
    _pw.clear();
    setState(() {
      _busy = false;
      _err = e;
    });
    if (e == null) await _lock();
  }

  Future<void> _askUnlock() async {
    final pw = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Leave desk mode'),
        content: TextField(
          controller: pw,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Desk password'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () async => Navigator.pop(c, await desk.unlock(pw.text)), child: const Text('Unlock')),
        ],
      ),
    );
    if (ok == true) {
      _tick?.cancel();
      await WakelockPlus.disable();
      await System.pin(false);
      if (mounted) Navigator.of(context).pop();
    } else if (ok == false && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wrong password')));
    }
  }

  Future<void> _leaveDemo() async {
    _tick?.cancel();
    await WakelockPlus.disable();
    await System.pin(false);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _tick?.cancel();
    desk.removeListener(_changed);
    _code.dispose();
    _pw.dispose();
    super.dispose();
  }

  String _hm(DateTime t) {
    final l = t.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState?>();
    final locked = _server ? desk.locked : s != null;
    return PopScope(
      canPop: !locked,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(child: locked ? _shown(s) : _login()),
      ),
    );
  }

  Widget _login() => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Front desk',
            style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text('Sign this phone in with the gym code and the desk password the owner set.', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 24),
          _field(_code, 'Gym code', false),
          const SizedBox(height: 12),
          _field(_pw, 'Desk password', true),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_err!, style: const TextStyle(color: Colors.redAccent)),
            ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _signIn, child: Text(_busy ? 'Signing in…' : 'Start desk mode')),
        ],
      ),
    ),
  );

  Widget _field(TextEditingController c, String label, bool hide) => TextField(
    controller: c,
    obscureText: hide,
    style: const TextStyle(color: Colors.white),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white60),
      border: const OutlineInputBorder(),
    ),
  );

  Widget _shown(AppState? s) {
    final String name, qr, short;
    final DateTime? until;
    if (_server) {
      (name, qr, short, until) = (desk.gymName ?? '', desk.qr ?? '', desk.short ?? '', desk.codeUntil);
    } else {
      // Demo build without a server: the local 6-hour code.
      (name, qr, short, until) = (s!.gym.name, s.deskCode(), s.deskShort(), DeskCode.expiresAt(s.now));
    }
    return Stack(
      children: [
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text('Scan to check in', style: TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: qr.isEmpty
                    ? const SizedBox(width: 280, height: 280, child: Center(child: CircularProgressIndicator()))
                    : QrImageView(data: qr, size: 280, padding: EdgeInsets.zero),
              ),
              const SizedBox(height: 20),
              if (short.isNotEmpty) Text('Or type $short', style: const TextStyle(color: Colors.white, fontSize: 24, letterSpacing: 2)),
              if (until != null) Text('Works until ${_hm(until)}', style: const TextStyle(color: Colors.white54)),
            ],
          ),
        ),
        Positioned(
          right: 8,
          top: 8,
          child: IconButton(
            tooltip: 'Leave desk mode',
            icon: const Icon(Icons.lock_outline, color: Colors.white38),
            onPressed: _server ? _askUnlock : _leaveDemo,
          ),
        ),
      ],
    );
  }
}
