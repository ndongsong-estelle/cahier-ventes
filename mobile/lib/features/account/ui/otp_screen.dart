import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sms_autofill/sms_autofill.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/providers.dart';
import '../account_flow.dart';
import 'widgets.dart';

/// Code reçu par SMS (remplissage automatique, "Renvoyer" après 60 s, expiration 10 min).
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> with CodeAutoFill {
  final _code = TextEditingController();
  Timer? _timer;
  int _wait = 60;
  String? _id;
  bool _busy = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    try {
      listenForCode();
    } catch (_) {
      // Remplissage automatique indisponible : saisie à la main.
    }
    Future.microtask(_send);
  }

  @override
  void codeUpdated() {
    if (code != null && code!.length == 6) {
      _code.text = code!;
      _verify();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _wait = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_wait <= 1) t.cancel();
      if (mounted) setState(() => _wait--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    try {
      cancel();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(authApiProvider)
          .smsSend(
            ref.read(accountFlowProvider).phone,
            await ref.read(sessionProvider.notifier).deviceInfo(),
          );
      if (!mounted) return;
      setState(() => _id = id);
      _code.clear();
      _startTimer();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    final id = _id;
    if (id == null || _code.text.length != 6 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(authApiProvider)
          .smsVerify(id, _code.text);
      _timer?.cancel();
      await ref.read(sessionProvider.notifier).signedIn(result);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = messageFor(e);
          if (e.code == 'expired') _wait = 0;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Code reçu par SMS')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Tapez le code reçu au ${ref.watch(accountFlowProvider).phone}',
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('sms-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 30, letterSpacing: 14),
            decoration: const InputDecoration(counterText: ''),
            onChanged: (v) {
              if (v.length == 6) _verify();
            },
          ),
          if (_error != null) Notice(_error!),
          const SizedBox(height: 16),
          BigButton(label: 'Continuer', busy: _busy, onPressed: _verify),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _wait > 0 || _sending ? null : _send,
            child: Text(
              _wait > 0 ? 'Renvoyer le code ($_wait s)' : 'Renvoyer le code',
            ),
          ),
        ],
      ),
    );
  }
}
