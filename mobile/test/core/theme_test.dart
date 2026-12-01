import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sellam_now/core/theme/app_theme.dart';
import 'package:sellam_now/core/theme/brand.dart';

void main() {
  test('les tokens Ladons sont ceux de 02-branding', () {
    expect(AppColors.navy, const Color(0xFF0E1A4F));
    expect(AppColors.violet, const Color(0xFF4A22B8));
    expect(AppColors.violet2, const Color(0xFF7B5CF0));
    expect(AppColors.coral, const Color(0xFFFF4F45));
    expect(AppColors.coralDark, const Color(0xFFE8392F));
    expect(AppColors.success, const Color(0xFF1B873F));
    expect(AppColors.text, const Color(0xFF2E3354));
    expect(AppColors.muted, const Color(0xFF646985));
    expect(AppColors.line, const Color(0xFFE6E4EF));
    expect(AppColors.tint, const Color(0xFFF7F5FF));
    expect(AppColors.tintCoral, const Color(0xFFFFF5F3));
  });

  test('le thème utilise violet, navy, Instrument Sans et Bitter', () {
    final theme = buildAppTheme();
    expect(theme.colorScheme.primary, AppColors.violet);
    expect(theme.colorScheme.error, AppColors.coralDark);
    expect(theme.appBarTheme.backgroundColor, AppColors.navy);
    expect(theme.textTheme.bodyMedium?.fontFamily, AppFonts.ui);
    expect(theme.textTheme.titleLarge?.fontFamily, AppFonts.title);
    expect(theme.textTheme.titleLarge?.fontWeight, FontWeight.w600);
    expect(theme.textTheme.displaySmall?.fontFamily, AppFonts.title);
    expect(theme.textTheme.bodyMedium!.fontSize, greaterThanOrEqualTo(16));
    final button = theme.filledButtonTheme.style!.minimumSize!.resolve(<WidgetState>{})!;
    expect(button.height, greaterThanOrEqualTo(52));
  });

  test('les polices sont embarquées', () {
    for (final f in [
      'InstrumentSans-400',
      'InstrumentSans-500',
      'InstrumentSans-600',
      'Bitter-600',
    ]) {
      expect(File('assets/fonts/$f.ttf').existsSync(), isTrue, reason: f);
    }
  });

  testWidgets('écran de démarrage : Sellam Now et "par Ladons" sur navy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: buildAppTheme(), home: const BrandSplash()),
    );
    expect(find.text('Sellam Now'), findsOneWidget);
    expect(find.text('par Ladons'), findsOneWidget);
    expect(find.byKey(const Key('brand-dot')), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.navy);
  });

  test('aucune couleur codée en dur hors lib/core/theme', () {
    final pattern = RegExp(r'Color\(0x|(?<![A-Za-z])Colors\.');
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('.g.dart')) continue;
      if (f.path.replaceAll(r'\', '/').contains('lib/core/theme/')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (pattern.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });
}
