import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_api.dart';
import '../../../core/auth/session.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor, normalizePhone;
import '../../account/ui/widgets.dart';
import '../store_api.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_account.dart';
import '../../../l10n/s_common.dart';
import '../../../l10n/s_store.dart';

/// Mon magasin : nom, téléphone, adresse, ville, logo (modifiable par le propriétaire).
class StoreScreen extends ConsumerWidget {
  const StoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(currentStoreProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.s.myShop)),
      body: store.when(
        data: (s) => _StoreForm(store: s),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: NoNetwork(
            message: e is ApiException ? messageFor(e) : '$e',
            onRetry: () => ref.invalidate(currentStoreProvider),
          ),
        ),
      ),
    );
  }
}

class _StoreForm extends ConsumerStatefulWidget {
  const _StoreForm({required this.store});
  final StoreInfo store;

  @override
  ConsumerState<_StoreForm> createState() => _StoreFormState();
}

class _StoreFormState extends ConsumerState<_StoreForm> {
  late final _name = TextEditingController(text: widget.store.name);
  late final _phone = TextEditingController(
    text: (widget.store.phone ?? '').replaceFirst('+237', ''),
  );
  late final _address = TextEditingController(text: widget.store.address);
  late final _city = TextEditingController(text: widget.store.city);
  late String? _logoUrl = widget.store.logoUrl;
  bool _busy = false;
  bool _logoBusy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final phone = _phone.text.trim().isEmpty
        ? null
        : normalizePhone(_phone.text);
    if (_name.text.trim().length < 2) {
      setState(() => _error = context.s.shopNameRequired);
      return;
    }
    if (_phone.text.trim().isNotEmpty && phone == null) {
      setState(() => _error = context.s.invalidPhone);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(storeApiProvider)
          .update(
            name: _name.text.trim(),
            phone: phone,
            address: _address.text.trim(),
            city: _city.text.trim(),
          );
      await ref.read(sessionProvider.notifier).shopNameChanged(saved.name);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.s.shopSaved)));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logo() async {
    final path = await ref.read(photoServiceProvider).pick();
    if (path == null) return;
    setState(() => _logoBusy = true);
    try {
      final saved = await ref.read(storeApiProvider).uploadLogo(path);
      if (mounted) setState(() => _logoUrl = saved.logoUrl);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    } finally {
      if (mounted) setState(() => _logoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = ref.watch(
      sessionProvider.select((s) => s.can('store.update')),
    );
    InputDecoration deco(String label, {String? prefix}) =>
        InputDecoration(labelText: label, prefixText: prefix);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Column(
            children: [
              _Logo(url: _logoUrl, name: _name.text),
              if (canEdit)
                TextButton.icon(
                  onPressed: _logoBusy ? null : _logo,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(_logoUrl == null ? context.s.addLogo : context.s.changeLogo),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          enabled: canEdit,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: deco(context.s.shopName),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _phone,
          enabled: canEdit,
          keyboardType: TextInputType.phone,
          decoration: deco(context.s.phone, prefix: '+237 '),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _address,
          enabled: canEdit,
          maxLength: 160,
          decoration: deco(context.s.address),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _city,
          enabled: canEdit,
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          decoration: deco(context.s.town),
        ),
        if (_error != null) Notice(_error!),
        const SizedBox(height: 12),
        if (canEdit)
          BigButton(label: context.s.save, busy: _busy, onPressed: _save)
        else
          Text(
            context.s.ownerOnlyShop,
            style: TextStyle(color: AppColors.muted),
          ),
      ],
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.url, required this.name});
  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? 'S' : name.trim()[0].toUpperCase();
    final fallback = CircleAvatar(
      radius: 40,
      backgroundColor: AppColors.tint,
      child: Text(letter, style: titleStyle(size: 30, color: AppColors.violet)),
    );
    final u = url;
    if (u == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.cardRadius),
      child: Image.network(
        u,
        width: 80,
        height: 80,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
