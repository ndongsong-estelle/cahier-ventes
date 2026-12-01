import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Photo de l'article (URL signée ou fichier local), sinon initiales sur fond de la charte.
class ProductPicture extends StatelessWidget {
  const ProductPicture({
    super.key,
    required this.name,
    this.url,
    this.localPath,
    this.size,
  });

  final String name;
  final String? url;
  final String? localPath;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final initials = words.isEmpty
        ? '?'
        : words.take(2).map((w) => w.characters.first.toUpperCase()).join();
    final color = AppColors.tilePalette[name.hashCode.abs() % AppColors.tilePalette.length];
    final fallback = ColoredBox(
      color: color,
      child: Center(
        child: Text(
          initials,
          style: titleStyle(size: (size ?? 120) / 3.2, color: AppColors.white),
        ),
      ),
    );
    Widget child = fallback;
    final path = localPath;
    final u = url;
    if (path != null && File(path).existsSync()) {
      child = Image.file(
        File(path),
        fit: BoxFit.cover,
        cacheWidth: 400,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (u != null) {
      child = Image.network(
        u,
        fit: BoxFit.cover,
        cacheWidth: 400,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return SizedBox(width: size, height: size, child: child);
  }
}
