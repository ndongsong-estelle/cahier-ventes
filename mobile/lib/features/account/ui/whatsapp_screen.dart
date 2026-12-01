import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_api.dart';
import '../../../core/auth/session.dart';
import '../../../core/providers.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../account_flow.dart';
import 'widgets.dart';

const whatsappButton = 'Vérifier avec WhatsApp';
const smsFallback = 'Pas de WhatsApp ? Recevoir un code par SMS';
const expiredText = 'Le délai est dépassé. Recommencez la vérification.';

/// Vérification par WhatsApp : l'utilisateur envoie un message prérempli, l'app attend le statut.
class WhatsAppScreen extends ConsumerStatefulWidget {
  const WhatsAppScreen({super.key});

  @override
  ConsumerState<WhatsAppScreen> createState() => _WhatsAppScreenState();
}

class _WhatsAppScreenState extends ConsumerState<WhatsAppScreen> {
  WhatsAppStart? _start;
  Timer? _timer;
  DateTime? _deadline;
  bool _busy = false;
  bool _polling = false;
  bool _expired = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_begin);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _begin() async {
    _timer?.cancel();
    setState(() {
      _busy = true;
      _expired = false;
      _error = null;
      _start = null;
    });
    final flow = ref.read(accountFlowProvider);
    try {
      final start = await ref
          .read(authApiProvider)
          .whatsappInit(
            flow.phone,
            await ref.read(sessionProvider.notifier).deviceInfo(),
          );
      if (!mounted) return;
      _deadline = DateTime.now().add(Duration(seconds: flow.config.ttlSeconds));
      setState(() => _start = start);
      _timer = Timer.periodic(
        Duration(seconds: flow.config.pollSeconds),
        (_) => _poll(),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _poll() async {
    final start = _start;
    if (start == null || _polling || _done) return;
    if (_deadline != null && DateTime.now().isAfter(_deadline!)) {
      _stop(expired: true);
      return;
    }
    _polling = true;
    try {
      final s = await ref.read(authApiProvider).whatsappStatus(start.id);
      if (!mounted) return;
      if (s.status == 'verified' && s.result != null) {
        _done = true;
        _timer?.cancel();
        await ref.read(sessionProvider.notifier).signedIn(s.result!);
      } else if (s.status == 'expired' || s.status == 'used') {
        _stop(expired: true);
      }
    } on ApiException catch (e) {
      // Réseau coupé un instant : on réessaie au prochain tour.
      if (!e.isNetwork && mounted) setState(() => _error = messageFor(e));
    } finally {
      _polling = false;
    }
  }

  void _stop({required bool expired}) {
    _timer?.cancel();
    if (mounted) setState(() => _expired = expired);
  }

  Future<void> _open() async {
    final start = _start;
    if (start == null) return;
    await ref.read(urlOpenerProvider)(start.link);
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(accountFlowProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Vérifier mon numéro')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Nous allons vérifier le ${flow.phone}.',
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 8),
          const Text(
            'Touchez le bouton : WhatsApp s’ouvre avec un message déjà écrit. Envoyez-le, puis revenez ici.',
            style: TextStyle(fontSize: 16, color: AppColors.muted),
          ),
          const SizedBox(height: 24),
          if (_error != null) Notice(_error!),
          if (_expired) ...[
            const Notice(expiredText),
            BigButton(
              label: 'Recommencer',
              icon: Icons.refresh,
              busy: _busy,
              onPressed: _begin,
            ),
          ] else ...[
            BigButton(
              label: whatsappButton,
              icon: Icons.chat_outlined,
              busy: _busy,
              onPressed: _start == null ? null : _open,
            ),
            if (_start != null) ...[
              const SizedBox(height: 20),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Icône fixe : une animation sans fin empêcherait les tests de se stabiliser.
                  Icon(Icons.hourglass_top, color: AppColors.violet2),
                  SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      'En attente de votre message…',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ],
          ],
          if (flow.config.sms) ...[
            const SizedBox(height: 24),
            TextButton(
              onPressed: () => context.pushReplacement(Routes.accountSms),
              child: const Text(smsFallback, textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
    );
  }
}
