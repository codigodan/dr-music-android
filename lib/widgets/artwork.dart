import 'package:cached_network_image/cached_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../data/models/track.dart';

/// Carátula cuadrada a partir de la miniatura de YouTube (recortada al centro).
class Artwork extends StatelessWidget {
  const Artwork({super.key, required this.track, this.size = 48, this.radius = AppRadius.sm, this.large = false});

  final Track? track;
  final double size;
  final double radius;

  /// Usa la miniatura grande (pantalla "Reproduciendo").
  final bool large;

  @override
  Widget build(BuildContext context) {
    final t = track;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: t == null
            ? _placeholder()
            : CachedNetworkImage(
                imageUrl: large ? t.thumbnailLarge : t.thumbnail,
                fit: BoxFit.cover,
                fadeInDuration: AppMotion.normal,
                placeholder: (_, _) => _placeholder(),
                errorWidget: (_, _, _) => large
                    ? CachedNetworkImage(imageUrl: t.thumbnail, fit: BoxFit.cover)
                    : _placeholder(),
              ),
      ),
    );
  }

  Widget _placeholder() => DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.logoGradient),
        child: Icon(LucideIcons.music, color: Colors.white70, size: size * .4),
      );
}
