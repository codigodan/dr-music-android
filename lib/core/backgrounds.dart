import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../data/covers/cover_finder.dart';
import '../data/local/local_music.dart';
import '../data/models/track.dart';

/// Fondos de "Reproduciendo". Los degradados van de arriba (halo) hacia el fondo de la app.
class NowPlayingBackground {
  const NowPlayingBackground(this.id, this.label, this.colors);
  final String id;
  final String label;

  /// Halo, transición y fondo (null en "cover": salen de la carátula).
  final List<Color>? colors;

  static const all = [
    NowPlayingBackground('cover', 'Colores de la carátula', null),
    NowPlayingBackground('azul', 'Azul DR', [Color(0x4722A6F2), Color(0x147C3AED), AppColors.bg]),
    NowPlayingBackground('aurora', 'Aurora', [Color(0x5510B981), Color(0x2206B6D4), AppColors.bg]),
    NowPlayingBackground('atardecer', 'Atardecer', [Color(0x55F97316), Color(0x22DB2777), AppColors.bg]),
    NowPlayingBackground('noche', 'Noche violeta', [Color(0x557C3AED), Color(0x224F46E5), AppColors.bg]),
    NowPlayingBackground('negro', 'Negro (ahorra batería)', [Color(0xFF000000), Color(0xFF000000), Color(0xFF000000)]),
  ];

  static NowPlayingBackground byId(String id) => all.firstWhere((b) => b.id == id, orElse: () => all.first);
  static const fallback = [Color(0x4722A6F2), Color(0x147C3AED), AppColors.bg];
}

/// Colores sacados de la carátula de cada canción (se calculan una vez y se recuerdan).
final coverColorsProvider = FutureProvider.family<List<Color>, String>((ref, id) async {
  final cached = _coverCache[id];
  if (cached != null) return cached;
  final provider = await _imageOf(id);
  if (provider == null) return NowPlayingBackground.fallback;
  try {
    final scheme = await ColorScheme.fromImageProvider(provider: provider, brightness: Brightness.dark)
        .timeout(const Duration(seconds: 6));
    final colors = [
      scheme.primary.withAlpha(0x70),
      scheme.tertiary.withAlpha(0x26),
      AppColors.bg,
    ];
    _coverCache[id] = colors;
    return colors;
  } catch (e) {
    debugPrint('DRBG sin colores de la carátula: $e');
    return NowPlayingBackground.fallback;
  }
});

final _coverCache = <String, List<Color>>{};

Future<ImageProvider?> _imageOf(String id) async {
  if (id.startsWith(Track.radioPrefix)) return null;
  if (id.startsWith(Track.localPrefix)) {
    final path = await localMusic.art(id) ?? await coverFinder.onlineCover(id);
    return path == null ? null : ResizeImage(FileImage(File(path)), width: 112);
  }
  // Miniatura pequeña de YouTube: basta para sacar colores y es rápida.
  return ResizeImage(CachedNetworkImageProvider('https://i.ytimg.com/vi/$id/mqdefault.jpg'), width: 112);
}
