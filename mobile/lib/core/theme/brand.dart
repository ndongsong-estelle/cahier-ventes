import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_common.dart';

/// "Sellam Now" + point coral (02-branding).
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.size = 34,
    this.color = AppColors.white,
  });
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text('Sellam Now', style: titleStyle(size: size, color: color)),
      Padding(
        padding: EdgeInsets.only(left: size * 0.12, bottom: size * 0.22),
        child: Container(
          key: const Key('brand-dot'),
          width: size * 0.28,
          height: size * 0.28,
          decoration: const BoxDecoration(
            color: AppColors.coral,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ],
  );
}

/// Écran de démarrage : fond navy, "Sellam Now", "par Ladons".
class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.navy,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: FittedBox(fit: BoxFit.scaleDown, child: BrandWordmark()),
          ),
          SizedBox(height: 12),
          Text(
            context.s.byLadons,
            style: TextStyle(fontSize: 16, color: AppColors.muted),
          ),
        ],
      ),
    ),
  );
}
