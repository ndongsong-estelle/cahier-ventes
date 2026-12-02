import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/providers.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/brand.dart';
import '../account_flow.dart';
import 'support.dart';
import 'widgets.dart';
import '../../../l10n/language_menu.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_account.dart';
import '../../../l10n/s_common.dart';

String get welcomeText => S.current.welcome;

/// Numéro +237, puis le parcours annoncé par /auth/config.
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;
  bool _offline = false;
  bool _noPin = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final phone = normalizePhone(_phone.text);
    if (phone == null) {
      setState(() => _error = context.s.invalidPhone);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _offline = false;
      _noPin = false;
    });
    try {
      final api = ref.read(authApiProvider);
      final config = await api.config();
      final support = config.supportWhatsapp;
      if (support != null && support.isNotEmpty) {
        ref.read(supportWhatsappProvider.notifier).set(support);
      }
      final flow = ref.read(accountFlowProvider.notifier);
      flow.update((_) => AccountFlow(phone: phone, config: config));
      if (!mounted) return;
      if (config.whatsapp) {
        context.push(Routes.accountWhatsapp);
      } else if (config.sms) {
        context.push(Routes.accountSms);
      } else {
        final check = await api.check(phone);
        flow.update((f) => f.copyWith(exists: check.exists));
        if (!mounted) return;
        if (check.exists && check.hasPin) {
          context.push(Routes.accountPin);
        } else if (check.exists) {
          setState(() => _noPin = true);
        } else {
          context.push(Routes.accountCreate);
        }
      }
    } on ApiException catch (e) {
      setState(() {
        _offline = e.isNetwork;
        _error = e.isNetwork ? null : messageFor(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notice = ref.watch(sessionProvider.select((s) => s.notice));
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Langue choisie avant même de se connecter (commerçants anglophones).
            const Align(alignment: Alignment.centerRight, child: LanguageMenu(compact: true)),
            if (notice != null) Notice(notice, color: AppColors.violet),
            const SizedBox(height: 32),
            const Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: BrandWordmark(color: AppColors.navy),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              welcomeText,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, color: AppColors.muted),
            ),
            const SizedBox(height: 40),
            if (_offline)
              NoNetwork(message: noNetworkMessage, onRetry: _continue)
            else ...[
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                style: const TextStyle(fontSize: 24),
                decoration: InputDecoration(
                  labelText: context.s.yourNumber,
                  prefixText: '+237 ',
                  prefixStyle: TextStyle(fontSize: 24, color: AppColors.text),
                ),
                onSubmitted: (_) => _continue(),
              ),
              if (_error != null) Notice(_error!),
              if (_noPin) ...[
                Notice(
                  context.s.noPinYet,
                ),
                OutlinedButton.icon(
                  onPressed: () => contactSupport(
                    ref,
                    context.s.supportNeedPin(ref.read(accountFlowProvider).phone),
                  ),
                  icon: const Icon(Icons.chat_outlined),
                  label: Text(context.s.contactSupport),
                ),
              ],
              const SizedBox(height: 24),
              BigButton(label: context.s.continueLabel, busy: _busy, onPressed: _continue),
            ],
          ],
        ),
      ),
    );
  }
}
