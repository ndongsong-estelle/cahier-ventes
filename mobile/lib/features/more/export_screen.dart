import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_more.dart';

Map<String, String> get exports => {
  'sales.csv': S.current.exportSales,
  'payments.csv': S.current.exportPayments,
  'debts.csv': S.current.exportDebts,
  'summary.pdf': S.current.exportSummary,
};

/// Exports du propriétaire : ventes, paiements, dettes en CSV (Excel) et récapitulatif PDF.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  String _period = 'month';
  String? _busy;

  (DateTime, DateTime) _range() {
    final now = DateTime.now();
    return switch (_period) {
      'last' => (DateTime(now.year, now.month - 1), DateTime(now.year, now.month, 0)),
      'week' => (now.subtract(Duration(days: now.weekday - 1)), now),
      _ => (DateTime(now.year, now.month), now),
    };
  }

  String _d(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';

  Future<void> _export(String file, String label) async {
    final (from, to) = _range();
    setState(() => _busy = file);
    try {
      final bytes = await ref.read(apiClientProvider).getBytes('/exports/$file?from=${_d(from)}&to=${_d(to)}');
      final name = '${file.split('.').first}-${_d(from)}.${file.split('.').last}';
      await ref.read(sharerProvider).shareBytes(Uint8List.fromList(bytes), fileName: name, text: label);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.exportError(e.isNetwork))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.s.export)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final p in {'week': context.s.thisWeek, 'month': context.s.thisMonth, 'last': context.s.lastMonth}.entries)
              ChoiceChip(label: Text(p.value), selected: _period == p.key, onSelected: (_) => setState(() => _period = p.key)),
          ],
        ),
        const SizedBox(height: 12),
        for (final e in exports.entries)
          Card(
            child: ListTile(
              leading: Icon(e.key.endsWith('.pdf') ? Icons.picture_as_pdf_outlined : Icons.table_chart_outlined, color: AppColors.violet),
              title: Text(e.value),
              trailing: _busy == e.key ? const Icon(Icons.hourglass_top) : const Icon(Icons.share_outlined),
              onTap: _busy == null ? () => _export(e.key, e.value) : null,
            ),
          ),
        const SizedBox(height: 8),
        Text(
          context.s.excelHint,
          style: TextStyle(color: AppColors.muted),
        ),
      ],
    ),
  );
}
