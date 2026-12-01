import 'package:material_ui/material_ui.dart';

/// Tokens Ladons (docs/sellam/02-branding.md). Seul endroit où des couleurs sont définies.
abstract final class AppColors {
  static const navy = Color(0xFF0E1A4F);
  static const violet = Color(0xFF4A22B8);
  static const violet2 = Color(0xFF7B5CF0);
  static const coral = Color(0xFFFF4F45);
  static const coralDark = Color(0xFFE8392F);
  static const success = Color(0xFF1B873F);
  static const text = Color(0xFF2E3354);
  static const muted = Color(0xFF646985);
  static const line = Color(0xFFE6E4EF);
  static const bg = Color(0xFFFFFFFF);
  static const tint = Color(0xFFF7F5FF);
  static const tintCoral = Color(0xFFFFF5F3);
  static const white = Color(0xFFFFFFFF);
  static const transparent = Color(0x00000000);

  // Noms historiques (écrans v4, retirés en S-14) rattachés aux tokens.
  static const green = success;
  static const red = coralDark;
  static const orange = violet2;
  static const orangeText = violet;
  static const background = bg;

  /// Fonds des vignettes d'articles sans photo.
  static const tilePalette = [navy, violet, violet2, coralDark, success, text];
}

abstract final class AppFonts {
  static const ui = 'InstrumentSans';
  static const title = 'Bitter';
}

abstract final class AppSizes {
  static const bodyText = 16.0;
  static const amountSmall = 28.0;
  static const amountLarge = 40.0;
  static const mainButtonHeight = 52.0;
  static const cardRadius = 12.0;
  static const controlRadius = 8.0;
  static const animation = Duration(milliseconds: 150);
}

/// Style des titres d'écran et des gros montants (Bitter 600).
TextStyle titleStyle({double size = 22, Color color = AppColors.navy}) =>
    TextStyle(
      fontFamily: AppFonts.title,
      fontWeight: FontWeight.w600,
      fontSize: size,
      color: color,
    );

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.violet,
    primary: AppColors.violet,
    onPrimary: AppColors.white,
    secondary: AppColors.violet2,
    error: AppColors.coralDark,
    surface: AppColors.bg,
    onSurface: AppColors.text,
    outline: AppColors.line,
  );
  final textTheme = TextTheme(
    bodyLarge: const TextStyle(fontSize: 17, color: AppColors.text),
    bodyMedium: const TextStyle(
      fontSize: AppSizes.bodyText,
      color: AppColors.text,
    ),
    bodySmall: const TextStyle(
      fontSize: AppSizes.bodyText,
      color: AppColors.muted,
    ),
    titleLarge: titleStyle(),
    titleMedium: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: AppColors.navy,
    ),
    labelLarge: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    headlineMedium: titleStyle(size: AppSizes.amountSmall),
    displaySmall: titleStyle(size: AppSizes.amountLarge),
  ).apply(fontFamily: AppFonts.ui);
  // apply() remplace aussi la police des titres : on remet Bitter.
  final themed = textTheme.copyWith(
    titleLarge: textTheme.titleLarge?.copyWith(fontFamily: AppFonts.title),
    headlineMedium: textTheme.headlineMedium?.copyWith(
      fontFamily: AppFonts.title,
    ),
    displaySmall: textTheme.displaySmall?.copyWith(fontFamily: AppFonts.title),
  );
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppSizes.controlRadius)),
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: AppFonts.ui,
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: themed,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: AppColors.white,
      elevation: 0,
      titleTextStyle: titleStyle(size: 20, color: AppColors.white),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.bg,
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppSizes.cardRadius)),
        side: BorderSide(color: AppColors.line),
      ),
    ),
    dividerColor: AppColors.line,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.violet,
        foregroundColor: AppColors.white,
        minimumSize: const Size(64, AppSizes.mainButtonHeight),
        textStyle: themed.labelLarge,
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.violet,
        minimumSize: const Size(64, AppSizes.mainButtonHeight),
        textStyle: themed.labelLarge,
        shape: buttonShape,
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.violet,
        minimumSize: const Size(48, 48),
        textStyle: themed.labelLarge,
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.tint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppSizes.controlRadius)),
        borderSide: BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppSizes.controlRadius)),
        borderSide: BorderSide(color: AppColors.line),
      ),
      labelStyle: TextStyle(fontSize: AppSizes.bodyText),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: AppColors.bg,
      indicatorColor: AppColors.tint,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? AppColors.violet
              : AppColors.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: AppFonts.ui,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? AppColors.violet
              : AppColors.muted,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.violet,
      foregroundColor: AppColors.white,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}
