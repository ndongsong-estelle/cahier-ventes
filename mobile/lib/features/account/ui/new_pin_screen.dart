import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/auth/weak_pin.dart';
import '../../../core/providers.dart';
import '../account_flow.dart';
import 'widgets.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_account.dart';
import '../../../l10n/s_common.dart';

/// Nouveau code secret : après un code provisoire, ou premier code (passage en mode sans vérification).
class NewPinScreen extends ConsumerStatefulWidget {
  const NewPinScreen({super.key});

  @override
  ConsumerState<NewPinScreen> createState() => _NewPinScreenState();
}

class _NewPinScreenState extends ConsumerState<NewPinScreen> {
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    String? problem;
    if (!RegExp(r'^\d{4}$').hasMatch(_pin.text)) {
      problem = context.s.pinFourDigits;
    } else if (isWeakPin(_pin.text)) {
      problem = context.s.weakPin;
    } else if (_pin.text != _pin2.text) {
      problem = context.s.pinsDiffer;
    }
    setState(() => _error = problem);
    if (problem != null) return;
    setState(() => _busy = true);
    final flow = ref.read(accountFlowProvider);
    final session = ref.read(sessionProvider.notifier);
    final first = ref.read(sessionProvider).needsPin;
    try {
      final me = await ref
          .read(authApiProvider)
          .changePin(first ? '' : flow.temporaryPin ?? '', _pin.text);
      await session.applyMe(me);
      session.pinChanged();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.s.pin)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (ref.watch(sessionProvider.select((s) => s.needsPin))) ...[
            Text(
              context.s.chooseNewPinWhy,
              style: TextStyle(fontSize: 17),
            ),
            const SizedBox(height: 16),
          ],
          PinField(
            label: context.s.chooseNewPin,
            controller: _pin,
          ),
          const SizedBox(height: 16),
          PinField(label: context.s.typeAgain, controller: _pin2),
          if (_error != null) Notice(_error!),
          const SizedBox(height: 24),
          BigButton(label: context.s.continueLabel, busy: _busy, onPressed: _save),
        ],
      ),
    );
  }
}
