import 'package:sellam_now/features/more/export_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

void main() {
  testWidgets('propriétaire : export Excel et récapitulatif partagés', (tester) async {
    final env = TestEnv();
    await env.loggedIn();
    env.server
      ..on('GET /exports/sales.csv', (_) => (200, '﻿Numéro;Date'.codeUnits))
      ..on('GET /exports/summary.pdf', (_) => (200, '%PDF'.codeUnits));
    await env.pump(tester);
    await tester.tap(find.text('Plus'));
    await settle(tester);
    await tapText(tester, 'Exporter');
    await tester.tap(find.text(exports['sales.csv']!));
    await settle(tester);
    await tester.tap(find.text(exports['summary.pdf']!));
    await settle(tester);
    expect(env.sharer.shared, hasLength(2));
    expect(env.sharer.shared.first, startsWith('sales-'));
    expect(env.sharer.shared.first, endsWith('.csv'));
    expect(env.sharer.shared.last, endsWith('.pdf'));
    final call = env.server.calls.firstWhere((c) => c.path.startsWith('/exports/sales.csv'));
    expect(call.path, contains('from='));
  });

  testWidgets('gérant : pas d export', (tester) async {
    final env = TestEnv();
    await env.loggedIn(role: 'MANAGER');
    await env.pump(tester);
    await tester.tap(find.text('Plus'));
    await settle(tester);
    expect(find.text('Exporter'), findsNothing);
  });
}
